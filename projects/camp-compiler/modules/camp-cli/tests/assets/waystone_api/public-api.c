#include "waystone.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CHECK(condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "%s:%d: %s\n", __func__, __LINE__, #condition); \
        return 0; \
    } \
} while (0)

struct Allocations {
    WstnAllocator *methods;
    unsigned live;
};

static void *track_allocate(void *context, uintptr_t size)
{
    struct Allocations *allocations = context;
    void *memory = malloc(size);
    if (memory != NULL)
        ++allocations->live;
    return memory;
}

static void *track_resize(void *context, void *memory, uintptr_t size)
{
    return memory == NULL ? track_allocate(context, size) : realloc(memory, size);
}

static void track_release(void *context, void *memory)
{
    struct Allocations *allocations = context;
    if (memory != NULL)
        --allocations->live;
    free(memory);
}

static size_t read_image(const char *path, uint8_t *bytes, size_t capacity)
{
    FILE *file = fopen(path, "rb");
    if (file == NULL)
        return 0;
    size_t length = fread(bytes, 1, capacity, file);
    int valid = feof(file) && !ferror(file);
    fclose(file);
    return valid ? length : 0;
}

static int check_image(const uint8_t *bytes, size_t length, WstnAllocator **allocator)
{
    enum { prefix_length = 92 };
    CHECK(length >= prefix_length);
    WstnPublishedWirImageIdentity prefix, identity;
    CHECK(Wstn_probeWirImage(bytes, prefix_length, length, NULL, 0, &prefix)
        == WstnWirImageProbeStatus_NEEDS_DIRECTORY);
    CHECK(prefix.directoryOffset >= prefix_length && prefix.directoryOffset <= length);
    CHECK(prefix.directorySize > 0 && prefix.directorySize <= length - prefix.directoryOffset);
    CHECK(Wstn_probeWirImage(bytes, prefix_length, length, bytes + prefix.directoryOffset,
        (size_t)prefix.directorySize, &identity) == WstnWirImageProbeStatus_OK);
    CHECK(identity.buildRecordOffset != 0 && !identity.metadataOnly);
    WstnWirModuleImage *image = Wstn_openWirImage(bytes, length, allocator);
    WstnPublishedWirImageExport entry;
    CHECK(image != NULL && WstnWirModuleImage_getExportCount(image) == 1);
    CHECK(WstnWirModuleImage_getExport(image, 0, &entry) && entry.function != 0);
    uintptr_t name_length;
    const uint8_t *name = WstnWirModuleImage_getStringBytes(image, entry.linkName, &name_length);
    const char expected[] = "member:publishedValue";
    CHECK(name != NULL && name_length == sizeof expected - 1 && memcmp(name, expected, name_length) == 0);
    CHECK(WstnWirModuleImage_getStringBytes(image, UINT32_MAX, &name_length) == NULL && name_length == 0);
    WstnWirModuleImage_destroy(image);
    return 1;
}

struct MetadataSink {
    unsigned begins, writes, commits, aborts;
    size_t length;
    uint8_t refuse;
    char json[65536];
};

static uint8_t begin_metadata(void *context)
{
    ++((struct MetadataSink *)context)->begins;
    return 1;
}

static uint8_t write_metadata(void *context, const uint8_t *bytes, uintptr_t length)
{
    struct MetadataSink *sink = context;
    ++sink->writes;
    if (sink->refuse || length >= sizeof sink->json - sink->length)
        return 0;
    memcpy(sink->json + sink->length, bytes, length);
    sink->length += length;
    sink->json[sink->length] = '\0';
    return 1;
}

static uint8_t commit_metadata(void *context)
{
    ++((struct MetadataSink *)context)->commits;
    return 1;
}

static void abort_metadata(void *context)
{
    ++((struct MetadataSink *)context)->aborts;
}

static int check_metadata(const uint8_t *bytes, size_t length, WstnAllocator **allocator)
{
    struct MetadataSink sink = {0};
    WstnMetadataJsonCallbacks callbacks = {&sink, begin_metadata, write_metadata, commit_metadata, abort_metadata};
    WstnMetadataJsonSelection selection = {0};
    WstnMetadataJsonSummary summary = Wstn_writeMetadataJson(bytes, length, &callbacks, &selection, allocator);
    CHECK(summary.succeeded && summary.bytesWritten == sink.length && summary.rowsWritten != 0);
    CHECK(sink.begins == 1 && sink.writes != 0 && sink.commits == 1 && sink.aborts == 0);
    CHECK(strstr(sink.json, "\"camp.api\"") != NULL && strstr(sink.json, "\"publishedValue\"") != NULL);

    sink = (struct MetadataSink){.refuse = 1};
    summary = Wstn_writeMetadataJson(bytes, length, &callbacks, &selection, allocator);
    CHECK(!summary.succeeded && sink.begins == 1 && sink.writes != 0 && sink.commits == 0 && sink.aborts == 1);
    return 1;
}

struct DeliverySink {
    size_t bytes;
    unsigned chunks;
    uint8_t makefile, readme, cancel;
};

static WstnTargetAotStatus write_file(void *context, const char *path, uint32_t path_length,
        const uint8_t *bytes, uint32_t length)
{
    struct DeliverySink *sink = context;
    if (path == NULL || path_length == 0 || (length != 0 && bytes == NULL))
        return WstnTargetAotStatus_SINK_FAILED;
    if (path_length == 8 && memcmp(path, "Makefile", 8) == 0)
        sink->makefile = 1;
    if (path_length == 9 && memcmp(path, "README.md", 9) == 0)
        sink->readme = 1;
    ++sink->chunks;
    sink->bytes += length;
    return WstnTargetAotStatus_OK;
}

static WstnTargetAotStatus poll_delivery(void *context)
{
    return ((struct DeliverySink *)context)->cancel ? WstnTargetAotStatus_CANCELLED : WstnTargetAotStatus_OK;
}

static int check_target_context(WstnWaystoneTargetCatalog *catalog, WstnAllocator **allocator)
{
    uint32_t selected = 0;
    uint32_t count = WstnWaystoneTargetCatalog_targetCount(catalog);
    for (uint32_t index = 0; index < count; ++index)
    {
        char name[64];
        uint32_t name_length;
        WstnCatalogTarget row;
        if (WstnWaystoneTargetCatalog_readTarget(catalog, index, &row, name, sizeof name, &name_length)
            && name_length == sizeof "windows-x16" - 1 && memcmp(name, "windows-x16", name_length) == 0)
            selected = row.identifier;
    }
    CHECK(selected != 0);
    uint32_t status;
    WstnWaystoneTargetContext *context = WstnWaystoneTargetCatalog_resolve(catalog, selected, NULL, 0, &status, allocator);
    CHECK(context != NULL && status == 0);
    WstnResolvedTargetIdentity identity = WstnWaystoneTargetContext_identity(context);
    WstnResolvedTargetDataLayout layout = WstnWaystoneTargetContext_dataLayout(context);
    CHECK(WstnWaystoneTargetContext_factEnabled(context, "ARCH_X16", 8));
    CHECK(identity.identifier == selected && identity.generation == WstnWaystoneTargetContext_catalogGeneration(context));
    CHECK(layout.status == WstnTargetDataLayoutStatus_AVAILABLE && layout.pointerBytes == 2 && layout.intBytes == 2);
    WstnTargetTypeSpecQuery type = {"_near", 5, 1, 0, 0};
    WstnResolvedTypeSpecRule type_rule = WstnWaystoneTargetContext_queryTypeSpec(context, &type);
    CHECK(type_rule.status == WstnTargetQueryStatus_APPLICABLE && type_rule.planKey == 1101 && type_rule.widthBytes == 2);
    WstnTargetCallSpecQuery call = {"_cdecl", 6, 1};
    WstnResolvedCallSpecRule call_rule = WstnWaystoneTargetContext_queryCallSpec(context, &call);
    CHECK(call_rule.status == WstnTargetQueryStatus_APPLICABLE && call_rule.runtimePlanKey == 2101
        && call_rule.callingConvention == WstnTargetCallingConvention_CDECL && call_rule.rightToLeft);
    WstnTargetConversionQuery conversion = {
        "_near", 5, "_far", 4, WstnTargetConversionOperandKind_POINTER, WstnTargetConversionOperandKind_POINTER,
    };
    WstnResolvedConversionRule conversion_rule = WstnWaystoneTargetContext_queryConversion(context, &conversion);
    CHECK(conversion_rule.status == WstnTargetQueryStatus_APPLICABLE && conversion_rule.runtimePlanKey == 3101
        && conversion_rule.classification == WstnTargetConversionKind_IMPLICIT && !conversion_rule.noOp);
    CHECK(WstnWaystoneTargetContext_queryTypeSpec(context, NULL).status == WstnTargetQueryStatus_MALFORMED);
    WstnWaystoneTargetContext_destroy(context);
    return 1;
}

static int check_delivery(WstnWirModuleImage *image, const char *host, WstnAllocator **allocator)
{
    uintptr_t host_length;
    const char *built_in_host = Wstn_getBuiltInHostTargetName(&host_length);
    CHECK(built_in_host != NULL && host_length == strlen(host) && memcmp(built_in_host, host, host_length) == 0);
    uint32_t status;
    WstnWaystoneTargetCatalogBuilder *builder = WstnWaystoneTargetCatalogBuilder_begin(0, 0, &status, allocator);
    CHECK(builder != NULL && status == 0);
    WstnWaystoneTargetCatalog *first = WstnWaystoneTargetCatalogBuilder_finish(builder, &status, allocator);
    CHECK(first != NULL && status == 0);
    WstnWaystoneTargetCatalog *catalog = WstnWaystoneTargetCatalogBuilder_finish(builder, &status, allocator);
    WstnWaystoneTargetCatalogBuilder_destroy(builder);
    CHECK(catalog != NULL && status == 0);
    uint32_t count = WstnWaystoneTargetCatalog_targetCount(first);
    CHECK(count != 0 && WstnWaystoneTargetCatalog_targetCount(catalog) == count);
    uint32_t fact_count = WstnWaystoneTargetCatalog_factCount(catalog);
    WstnCatalogFact fact[2] = {0};
    CHECK(fact_count >= 2 && WstnWaystoneTargetCatalog_readFacts(catalog, 0, fact, 2) == 2);
    CHECK(fact[0].length > 0 && fact[0].name[0] != '\0');
    CHECK(WstnWaystoneTargetCatalog_readFacts(catalog, fact_count - 1, fact, 2) == 1);
    CHECK(WstnWaystoneTargetCatalog_readFacts(catalog, fact_count, fact, 2) == 0);
    uint32_t variant_count = WstnWaystoneTargetCatalog_variantCount(catalog);
    WstnCatalogVariant variant[2] = {0};
    CHECK(variant_count >= 2 && WstnWaystoneTargetCatalog_readVariants(catalog, 0, variant, 2) == 2);
    CHECK(variant[0].identifier != 0 && variant[0].targetLength != 0
        && variant[0].dimensionLength != 0 && variant[0].nameLength != 0);
    CHECK(WstnWaystoneTargetCatalog_readVariants(catalog, variant_count - 1, variant, 2) == 1);
    CHECK(WstnWaystoneTargetCatalog_readVariants(catalog, variant_count, variant, 2) == 0);
    WstnCatalogSpec spec[2] = {0};
    uint32_t type_count = WstnWaystoneTargetCatalog_specCount(catalog, WstnCatalogSpecKind_TYPE);
    uint32_t call_count = WstnWaystoneTargetCatalog_specCount(catalog, WstnCatalogSpecKind_CALL);
    CHECK(type_count >= 2 && call_count >= 2);
    CHECK(WstnWaystoneTargetCatalog_readSpecs(catalog, WstnCatalogSpecKind_TYPE, 0, spec, 2) == 2);
    CHECK(spec[0].identifier != 0 && spec[0].length != 0 && spec[0].compatibilityKey != 0);
    CHECK(WstnWaystoneTargetCatalog_readSpecs(catalog, WstnCatalogSpecKind_CALL, call_count - 1, spec, 2) == 1);
    CHECK(WstnWaystoneTargetCatalog_readSpecs(catalog, WstnCatalogSpecKind_CALL, call_count, spec, 2) == 0);
    CHECK(check_target_context(catalog, allocator));
    WstnWaystoneTargetCatalog_destroy(first);
    char name[64];
    uint32_t name_length;
    WstnCatalogTarget target_row;
    CHECK(WstnWaystoneTargetCatalog_readTarget(catalog, 0, &target_row, name, sizeof name, &name_length));
    CHECK(name_length != 0 && name_length < sizeof name);
    WstnWaystoneTargetContext *target = WstnWaystoneTargetCatalog_resolve(catalog, target_row.identifier, NULL, 0,
        &status, allocator);
    CHECK(target != NULL && status == 0 && WstnWaystoneTargetContext_factCount(target) != 0);
    WstnWaystoneTargetContext_destroy(target);

    WstnAotDeliveryRequest *request = WstnAotDeliveryRequest_begin(allocator);
    CHECK(request != NULL);
    WstnAotDeliveryRequest_setCatalog(request, catalog);
    WstnAotDeliveryText delivery_target = {host, (uint32_t)strlen(host)};
    WstnAotDeliveryRequest_setTargets(request, &delivery_target, 1);
    WstnAotDeliveryOptions options = {
        .artifact = WstnTargetAotArtifactKind_EXECUTABLE,
        .name = {"delivery_main", 13},
    };
    WstnAotDeliveryRequest_setOptions(request, &options);
    uintptr_t length;
    const uint8_t *bytes = WstnWirModuleImage_getBytes(image, &length);
    CHECK(bytes != NULL && length != 0 && length <= UINT32_MAX);
    WstnAotImageInput input = {.bytes = bytes, .length = (uint32_t)length};
    CHECK(WstnAotDeliveryRequest_addImage(request, &input) == WstnTargetAotStatus_OK);
    struct DeliverySink sink = {0};
    WstnAotDeliveryWriter writer = {&sink, write_file, poll_delivery};
    WstnWirDiagnosticCode diagnostic;
    CHECK(WstnAotDeliveryRequest_stream(request, &writer, &diagnostic, allocator) == WstnTargetAotStatus_OK);
    CHECK(diagnostic == WstnWirDiagnosticCode_OK && sink.makefile && sink.readme && sink.bytes != 0);
    sink = (struct DeliverySink){.cancel = 1};
    CHECK(WstnAotDeliveryRequest_stream(request, &writer, &diagnostic, allocator) == WstnTargetAotStatus_CANCELLED);
    CHECK(sink.chunks == 0);
    WstnAotDeliveryRequest_destroy(request);
    WstnWaystoneTargetCatalog_destroy(catalog);
    return 1;
}

static int check_emitter_constants(WstnWaystoneWirEmitter *emitter, WstnWirTypeId integer,
    WstnWirTypeId record, WstnWirFieldId field, WstnWirPredicateId predicate)
{
    WstnWirConstantRequest request = {.kind = WstnWirConstExprKind_SIZEOF, .type = UINT32_MAX};
    CHECK(WstnWaystoneWirEmitter_declareConstant(emitter, NULL) == 0);
    CHECK(WstnWaystoneWirEmitter_declareConstant(emitter, &request) == 0);
    request.type = record;
    WstnWirConstExprId size = WstnWaystoneWirEmitter_declareConstant(emitter, &request);
    CHECK(size != 0 && WstnWaystoneWirEmitter_declareConstant(emitter, &request) == size);
    request = (WstnWirConstantRequest){.kind = WstnWirConstExprKind_OFFSETOF, .field = field};
    WstnWirConstExprId offset = WstnWaystoneWirEmitter_declareConstant(emitter, &request);
    request = (WstnWirConstantRequest){.kind = WstnWirConstExprKind_ADD, .left = size, .right = offset};
    WstnWirConstExprId sum = WstnWaystoneWirEmitter_declareConstant(emitter, &request);
    request = (WstnWirConstantRequest){.kind = WstnWirConstExprKind_PREDICATE, .type = integer, .predicate = predicate};
    WstnWirConstExprId condition = WstnWaystoneWirEmitter_declareConstant(emitter, &request);
    request = (WstnWirConstantRequest){.kind = WstnWirConstExprKind_SELECT, .type = integer,
        .left = size, .right = sum, .condition = condition};
    WstnWirConstExprId count = WstnWaystoneWirEmitter_declareConstant(emitter, &request);
    WstnWirTypeRequest array = {.kind = WstnWirTypeKind_ARRAY, .relatedType = integer, .count = count};
    CHECK(offset != 0 && sum != 0 && condition != 0 && count != 0 && WstnWaystoneWirEmitter_internType(emitter, &array) != 0);
    WstnWirPositiveRequirement requirement = {.value = count, .line = 1, .column = 1,
        .file = WstnWaystoneWirEmitter_internString(emitter, "src/sizes.camp", 14),
        .text = WstnWaystoneWirEmitter_internString(emitter, "array length", 12)};
    CHECK(WstnWaystoneWirEmitter_requirePositive(emitter, &requirement) != 0);
    return 1;
}

static int check_emitter_initializers(WstnWaystoneWirEmitter *emitter, WstnWirTypeId integer,
    WstnWirTypeId record, WstnWirFieldId field, WstnWirTypeId pointer)
{
    WstnWirConstExprId three = WstnWaystoneWirEmitter_internLiteral(emitter, integer, 3);
    WstnWirInitializerRequest request = {.kind = WstnWirConstExprKind_INIT_FIELD, .field = field};
    WstnWirConstExprId field_path = WstnWaystoneWirEmitter_declareInitializer(emitter, &request);
    request = (WstnWirInitializerRequest){.kind = WstnWirConstExprKind_INIT_STORE,
        .type = integer, .value = three, .path = field_path};
    WstnWirConstExprId store = WstnWaystoneWirEmitter_declareInitializer(emitter, &request);
    WstnWirStringId name = WstnWaystoneWirEmitter_internString(emitter, "object", 6);
    WstnWirGlobalId object = WstnWaystoneWirEmitter_declareGlobal(emitter, name, record, store, 0);
    request = (WstnWirInitializerRequest){.kind = WstnWirConstExprKind_INIT_GLOBAL_SUBOBJECT_ADDRESS,
        .type = pointer, .global = object, .sourceType = integer, .sourcePath = field_path};
    WstnWirConstExprId address = WstnWaystoneWirEmitter_declareInitializer(emitter, &request);
    name = WstnWaystoneWirEmitter_internString(emitter, "object_field", 12);
    CHECK(field_path != 0 && store != 0 && object != 0 && address != 0);
    CHECK(WstnWaystoneWirEmitter_declareGlobal(emitter, name, pointer, address, 1) != 0);
    const uint8_t bytes[] = {7, 8, 9};
    name = WstnWaystoneWirEmitter_internString(emitter, "blob", 4);
    WstnWirRodataId data = WstnWaystoneWirEmitter_declareData(emitter, name, bytes, sizeof bytes, 1);
    WstnWirTypeId unit = WstnWaystoneWirEmitter_addPrimitiveType(emitter, WstnWirPrimitiveType_U8);
    WstnWirTypeRequest array = {.kind = WstnWirTypeKind_ARRAY, .relatedType = unit, .count = three};
    WstnWirTypeId array_id = WstnWaystoneWirEmitter_internType(emitter, &array);
    request = (WstnWirInitializerRequest){.kind = WstnWirConstExprKind_BYTES, .type = array_id, .data = data};
    WstnWirConstExprId contents = WstnWaystoneWirEmitter_declareInitializer(emitter, &request);
    name = WstnWaystoneWirEmitter_internString(emitter, "object_bytes", 12);
    CHECK(data != 0 && array_id != 0 && contents != 0);
    CHECK(WstnWaystoneWirEmitter_declareGlobal(emitter, name, array_id, contents, 1) != 0);
    return 1;
}

static int check_emitter_types(WstnWaystoneWirEmitter *emitter, WstnWirTypeId integer)
{
    WstnWirTypeRequest primitive = {.kind = WstnWirTypeKind_PRIMITIVE, .primitive = WstnWirPrimitiveType_C_INT};
    CHECK(WstnWaystoneWirEmitter_internType(emitter, &primitive) == integer);
    WstnWirTypeRequest pointer = {.kind = WstnWirTypeKind_POINTER, .relatedType = integer,
        .addressSpace = WstnWirAddressSpace_DATA, .pointerFlavor = WstnWirPointerFlavor_DATA};
    WstnWirTypeId pointer_id = WstnWaystoneWirEmitter_internType(emitter, &pointer);
    CHECK(pointer_id != 0 && WstnWaystoneWirEmitter_internType(emitter, &pointer) == pointer_id);
    WstnWirTypeRequest distinct_pointer = pointer;
    distinct_pointer.distinct = 1;
    WstnWirTypeId distinct_id = WstnWaystoneWirEmitter_internType(emitter, &distinct_pointer);
    CHECK(distinct_id != 0 && distinct_id != pointer_id);
    WstnWirConstantRequest literal = {.kind = WstnWirConstExprKind_LITERAL, .type = integer, .literalValue = 3};
    WstnWirConstExprId value = WstnWaystoneWirEmitter_declareConstant(emitter, &literal);
    CHECK(value != 0 && WstnWaystoneWirEmitter_declareConstant(emitter, &literal) != value);
    WstnWirConstExprId length = WstnWaystoneWirEmitter_internLiteral(emitter, integer, 3);
    WstnWirTypeRequest array = {.kind = WstnWirTypeKind_ARRAY, .relatedType = integer, .count = length};
    WstnWirTypeId array_id = WstnWaystoneWirEmitter_internType(emitter, &array);
    CHECK(length != 0 && array_id != 0 && WstnWaystoneWirEmitter_internType(emitter, &array) == array_id);
    WstnWirTypeId parameters[] = {integer};
    WstnWirTypeRequest function = {.kind = WstnWirTypeKind_FUNCTION, .relatedType = integer, .parameters = parameters,
        .parameterCount = 1, .addressSpace = WstnWirAddressSpace_DATA, .pointerFlavor = WstnWirPointerFlavor_DATA};
    WstnWirTypeId function_id = WstnWaystoneWirEmitter_internType(emitter, &function);
    CHECK(function_id != 0 && WstnWaystoneWirEmitter_internType(emitter, &function) == function_id);
    WstnWirFactId fact = WstnWaystoneWirEmitter_internFact(emitter, "OS_WINDOWS", 10);
    WstnWirPredicateId predicate = WstnWaystoneWirEmitter_internPredicate(emitter, WstnWirPredicateOpcode_FACT, fact, 0, 0);
    CHECK(predicate != 0 && WstnWaystoneWirEmitter_internPredicate(emitter, WstnWirPredicateOpcode_FACT, fact, 0, 0) == predicate);
    WstnWirStringId record_name = WstnWaystoneWirEmitter_internString(emitter, "Record", 6);
    WstnWirTypeRequest record_type = {.kind = WstnWirTypeKind_STRUCT, .name = record_name,
        .layout = WstnWirCRecordLayout_COMPLETE};
    WstnWirTypeId record = WstnWaystoneWirEmitter_internType(emitter, &record_type);
    WstnWirTypeRequest linked_type = pointer;
    linked_type.relatedType = record;
    WstnWirTypeId linked = WstnWaystoneWirEmitter_internType(emitter, &linked_type);
    WstnWirFieldDeclaration fields[] = {
        {WstnWaystoneWirEmitter_internString(emitter, "value", 5), integer},
        {WstnWaystoneWirEmitter_internString(emitter, "next", 4), linked},
    };
    CHECK(record != 0 && linked != 0 && WstnWaystoneWirEmitter_declareTypeFields(emitter, integer, fields, 2) == 0);
    WstnWirFieldId first_field = WstnWaystoneWirEmitter_declareTypeFields(emitter, record, fields, 2);
    WstnWirTypeShape type_shapes[2];
    CHECK(WstnWaystoneWirEmitter_copyTypeShapes(emitter, 0, type_shapes, 2) == 0);
    CHECK(WstnWaystoneWirEmitter_copyTypeShapes(emitter, record, type_shapes, 2) == 2);
    CHECK(type_shapes[0].kind == WstnWirTypeKind_STRUCT && type_shapes[0].firstField == first_field);
    CHECK(type_shapes[1].kind == WstnWirTypeKind_POINTER && type_shapes[1].relatedType == record);
    WstnWirFieldShape field_shapes[2];
    CHECK(WstnWaystoneWirEmitter_copyFieldShapes(emitter, first_field, field_shapes, 2) == 2);
    CHECK(field_shapes[0].owner == record && field_shapes[0].value == integer);
    CHECK(field_shapes[1].owner == record && field_shapes[1].value == linked);
    CHECK(first_field == 1 && check_emitter_constants(emitter, integer, record, first_field + 1, predicate));
    CHECK(check_emitter_initializers(emitter, integer, record, first_field, pointer_id));
    const WstnWirNamedValueInput values[] = {{WstnWaystoneWirEmitter_internString(emitter, "Seven", 5), 7}};
    WstnWirTypeRequest named = {.kind = WstnWirTypeKind_NAMED, .relatedType = integer,
        .name = WstnWaystoneWirEmitter_internString(emitter, "Choice", 6), .namedValues = values, .namedValueCount = 1};
    CHECK(WstnWaystoneWirEmitter_internType(emitter, &named) != 0);
    WstnWirTypeRequest fallback = {.kind = WstnWirTypeKind_BOUND_ARM, .primitive = WstnWirPrimitiveType_I32};
    WstnWirTypeId fallback_id = WstnWaystoneWirEmitter_internType(emitter, &fallback);
    WstnWirTypeRequest guarded = {.kind = WstnWirTypeKind_BOUND_ARM, .primitive = WstnWirPrimitiveType_I64,
        .relatedType = fallback_id, .availability = predicate};
    WstnWirTypeId guarded_id = WstnWaystoneWirEmitter_internType(emitter, &guarded);
    WstnWirTypeRequest bound = {.kind = WstnWirTypeKind_BOUND_INT, .relatedType = guarded_id};
    CHECK(fallback_id != 0 && guarded_id != 0 && WstnWaystoneWirEmitter_internType(emitter, &bound) != 0);
    return 1;
}

static int check_emitter_declarations(WstnAllocator **allocator)
{
    WstnWaystoneWirEmitter *emitter = WstnWaystoneWirEmitter_begin(1, allocator);
    CHECK(emitter != NULL);
    WstnWirTypeId integer = WstnWaystoneWirEmitter_addPrimitiveType(emitter, WstnWirPrimitiveType_C_INT);
    WstnWirStringId provider = WstnWaystoneWirEmitter_internString(emitter, "provider", 8);
    WstnWirStringId entry = WstnWaystoneWirEmitter_internString(emitter, "value", 5);
    WstnWirTypeId parameter_types[] = {integer, integer};
    WstnWirStringId parameter_names[] = {entry, entry};
    WstnWirFunctionDeclaration signature = {.name = entry, .result = integer, .parameters = parameter_types,
        .parameterCount = 2, .parameterNames = parameter_names, .callingConvention = WstnWirCallingConvention_CDECL};
    CHECK(WstnWaystoneWirEmitter_declareFunctionWithSignature(emitter, &signature) == 0);
    WstnWirFunctionId declaration = WstnWaystoneWirEmitter_reserveFunction(emitter, entry, integer, 1);
    uint32_t duplicate = 0;
    CHECK(declaration != 0 && WstnWaystoneWirEmitter_setFunctionNames(emitter, declaration, parameter_names, 1, &duplicate));
    CHECK(WstnWaystoneWirEmitter_setFunctionAbi(emitter, declaration, integer, parameter_types, 1, 0,
        WstnWirCallingConvention_CDECL, NULL, 0));
    WstnWirTypeId result_type;
    CHECK(WstnWaystoneWirEmitter_copyEntityTypes(emitter, WstnWirEntityTypeKind_FUNCTION_RESULT, declaration, &result_type, 1) == 1
        && result_type == integer);
    WstnWirImportDeclaration reference = {.source = WstnWirImportSource_WIR_MODULE,
        .kind = WstnWirSymbolKind_SYMBOL_FUNCTION, .provider = provider, .entry = entry, .function = declaration};
    WstnWirImportId imported = WstnWaystoneWirEmitter_declareImport(emitter, &reference);
    CHECK(declaration != 0 && imported != 0);
    CHECK(WstnWaystoneWirEmitter_declareModule(emitter, "provider", 8, "iface-v1", 8) == 1);
    WstnWirFactId windows = WstnWaystoneWirEmitter_internFact(emitter, "OS_WINDOWS", 10);
    WstnWirPredicateId guarded = WstnWaystoneWirEmitter_internPredicate(emitter, WstnWirPredicateOpcode_FACT, windows, 0, 0);
    WstnWirConditionRecord availability = {.entityKind = WstnWirConditionEntityKind_IMPORT, .entityId = imported, .predicate = guarded};
    CHECK(guarded != 0 && !WstnWaystoneWirEmitter_declareConditions(emitter, NULL, 1));
    CHECK(WstnWaystoneWirEmitter_declareConditions(emitter, &availability, 1));
    WstnWirStringId name = WstnWaystoneWirEmitter_internString(emitter, "counter", 7);
    WstnWirConstExprId three = WstnWaystoneWirEmitter_internLiteral(emitter, integer, 3);
    WstnWirGlobalId global = WstnWaystoneWirEmitter_declareGlobal(emitter, name, integer, three, 1);
    CHECK(global != 0 && WstnWaystoneWirEmitter_declareExport(emitter, WstnWirSymbolKind_SYMBOL_GLOBAL, name, 0, global) != 0);
    name = WstnWaystoneWirEmitter_internString(emitter, "answer", 6);
    WstnWirFunctionId function = WstnWaystoneWirEmitter_declareFunction(emitter, name, integer, NULL, 0);
    CHECK(function != 0 && WstnWaystoneWirEmitter_declareExport(emitter, WstnWirSymbolKind_SYMBOL_FUNCTION, name, function, 0) != 0);
    const WstnWirLocalDeclaration locals[] = {{integer, 0}, {integer, 0}};
    CHECK(WstnWaystoneWirEmitter_declareLocals(emitter, 0, locals, 2) == 0);
    CHECK(WstnWaystoneWirEmitter_declareLocals(emitter, function, locals, 2) == 1);
    CHECK(WstnWaystoneWirEmitter_declareLocals(emitter, function, locals, 1) == 3);
    uint32_t registers[] = {integer};
    uint32_t code[] = {0x04u | (37u << 16), 0x95u};
    CHECK(WstnWaystoneWirEmitter_emitCode(emitter, function, registers, 1, code, 2));
    WstnWirSourceFileId main_file = WstnWaystoneWirEmitter_declareSourceFile(emitter, "src/main.camp", 13);
    WstnWirSourceFileId inline_file = WstnWaystoneWirEmitter_declareSourceFile(emitter, "src/inline.camp", 15);
    CHECK(main_file != 0 && inline_file != 0 && main_file != inline_file);
    CHECK(WstnWaystoneWirEmitter_declareSourceFile(emitter, "src/main.camp", 13) == main_file);
    WstnWirOriginDeclaration origin = {.kind = WstnWirOriginKind_FUNCTION, .entity = function, .file = main_file};
    CHECK(WstnWaystoneWirEmitter_declareOrigins(emitter, &origin, 1));
    WstnWirDebugRow locations[] = {
        {.function = function, .pc = 0, .file = main_file, .line = 1, .column = 1},
        {.function = function, .pc = 1, .file = inline_file, .line = 2, .column = 1},
    };
    CHECK(WstnWaystoneWirEmitter_addDebugRows(emitter, locations, 2));
    const WstnWirMetadataSetData metadata_set[] = {{.id = 1, .schemaName = 1, .schemaMajor = 1, .tableCount = 1}};
    char schema_name[] = "schema", table_name[] = "table", column_name[] = "value";
    const WstnWirMetadataStringData strings[] = {
        {1, schema_name, sizeof schema_name - 1},
        {2, table_name, sizeof table_name - 1},
        {3, column_name, sizeof column_name - 1},
    };
    uint8_t rows[] = {7, 0, 0, 0};
    const WstnWirMetadataTableData table[] = {{.id = 1, .setId = 1, .name = 2, .keyWidth = 2,
        .rowCount = 1, .rowStride = 4, .columnCount = 1, .rows = rows, .rows_length = sizeof rows}};
    const WstnWirMetadataColumnData column[] = {{.id = 1, .tableId = 1, .name = 3,
        .type = WstnWirMetadataPhysicalType_U32, .nullBit = 0xff}};
    CHECK(WstnWaystoneWirEmitter_addMetadata(emitter, metadata_set, 1, table, 1, column, 1, NULL, 0, strings, 3)
        == WstnWirDiagnosticCode_OK);
    rows[0] = 91;
    schema_name[0] = 'X';
    const WstnWirMetadataIndexData bad_index[] = {{.id = 1, .tableId = 1, .rowIdWidth = 3}};
    CHECK(WstnWaystoneWirEmitter_addMetadata(emitter, metadata_set, 1, table, 1, column, 1, bad_index, 1, strings, 3)
        == WstnWirDiagnosticCode_METADATA_SCHEMA_INVALID);
    WstnWirDiagnosticCode diagnostic;
    WstnWirModuleImage *image = WstnWaystoneWirEmitter_finish(emitter, &diagnostic, allocator);
    WstnWaystoneWirEmitter_destroy(emitter);
    CHECK(image != NULL && diagnostic == WstnWirDiagnosticCode_OK && WstnWirModuleImage_getExportCount(image) == 2);
    uintptr_t byte_count;
    const uint8_t *bytes = WstnWirModuleImage_getBytes(image, &byte_count);
    WstnMetadataCatalogView catalog;
    CHECK(Wstn_readPublishedMetadataCatalog(bytes, byte_count, &catalog) == WstnWirDiagnosticCode_OK);
    CHECK(catalog.setCount == 1 && catalog.tableCount == 1 && catalog.columnCount == 1);
    WstnMetadataCatalogSet set;
    CHECK(Wstn_readPublishedMetadataSet(bytes, &catalog, 0, &set) && set.nameLength == 6
        && memcmp(bytes + set.nameOffset, "schema", 6) == 0);
    WstnMetadataCatalogTable emitted_table;
    CHECK(Wstn_readPublishedMetadataTable(bytes, &catalog, 0, &emitted_table)
        && emitted_table.rowCount == 1 && emitted_table.nameLength == 5);
    WstnWirModuleImage_destroy(image);
    return 1;
}

static int check_emission(const char *host, WstnAllocator **allocator)
{
    WstnWaystoneWirEmitter *emitter = WstnWaystoneWirEmitter_begin(1, allocator);
    CHECK(emitter != NULL);
    uint32_t integer = WstnWaystoneWirEmitter_addPrimitiveType(emitter, WstnWirPrimitiveType_C_INT);
    CHECK(integer != 0 && check_emitter_types(emitter, integer));
    uint32_t name = WstnWaystoneWirEmitter_internString(emitter, "main", 4);
    uint32_t function = WstnWaystoneWirEmitter_declareFunction(emitter, name, integer, NULL, 0);
    CHECK(integer != 0 && name != 0 && function != 0);
    CHECK(WstnWaystoneWirEmitter_addFunctionExport(emitter, name, function) != 0);
    uint32_t helper_name = WstnWaystoneWirEmitter_internString(emitter, "helper", 6);
    WstnWirFunctionId helper = WstnWaystoneWirEmitter_declareFunction(emitter, helper_name, integer, NULL, 0);
    // LDI16 r0, 37 followed by RET r0.
    uint32_t helper_code[] = {0x04u | (37u << 16), 0x95u};
    CHECK(helper != 0);
    WstnWirCallRequest request = {.kind = WstnWirOpcode_CALL_D, .caller = function, .callee = helper,
        .returnType = integer};
    WstnWirInstruction call = WstnWaystoneWirEmitter_declareCall(emitter, &request);
    CHECK((call & 255u) == WstnWirOpcode_CALL_D);
    uint32_t instructions[] = {call, 0x95u};
    CHECK(WstnWaystoneWirEmitter_emitCode(emitter, function, &integer, 1, instructions, 2));
    CHECK(WstnWaystoneWirEmitter_emitCode(emitter, helper, &integer, 1, helper_code, 2));
    WstnWirDiagnosticCode diagnostic;
    WstnWirModuleImage *image = WstnWaystoneWirEmitter_finish(emitter, &diagnostic, allocator);
    WstnWaystoneWirEmitter_destroy(emitter);
    WstnPublishedWirImageExport entry;
    CHECK(image != NULL && diagnostic == WstnWirDiagnosticCode_OK);
    CHECK(WstnWirModuleImage_getExportCount(image) == 1 && WstnWirModuleImage_getExport(image, 0, &entry));
    CHECK(entry.function == function && check_delivery(image, host, allocator));
    WstnWirModuleImage_destroy(image);

    emitter = WstnWaystoneWirEmitter_begin(1, allocator);
    CHECK(emitter != NULL);
    integer = WstnWaystoneWirEmitter_addPrimitiveType(emitter, WstnWirPrimitiveType_C_INT);
    name = WstnWaystoneWirEmitter_internString(emitter, "broken", 6);
    function = WstnWaystoneWirEmitter_declareFunction(emitter, name, integer, NULL, 0);
    uint32_t invalid_code[] = {0x04u, 0xffu, 0x95u};
    CHECK(function != 0 && WstnWaystoneWirEmitter_emitCode(emitter, function, &integer, 1, invalid_code, 3));
    WstnWirEmissionReport report = {0};
    CHECK(WstnWaystoneWirEmitter_finishWithReport(emitter, &report, allocator) == NULL);
    WstnWaystoneWirEmitter_destroy(emitter);
    CHECK(report.diagnostic == WstnWirDiagnosticCode_INVALID_OPCODE && report.emittedInstructionCount == 3);
    CHECK(report.problemCount != 0 && report.problems[0].code == WstnWirDiagnosticCode_INVALID_OPCODE);
    CHECK(report.problems[0].function == function && report.problems[0].hasInstruction
        && report.problems[0].instruction == 1);
    return 1;
}

static int check_link(const char *app_path, const char *provider_path, WstnAllocator **allocator)
{
    uint8_t app[4096], provider[4096];
    size_t app_length = read_image(app_path, app, sizeof app);
    size_t provider_length = read_image(provider_path, provider, sizeof provider);
    CHECK(app_length != 0 && provider_length != 0);
    WstnRuntimeLinkRequest *request = WstnRuntimeLinkRequest_begin(allocator);
    CHECK(request != NULL);
    WstnRuntimeModuleInput root = {
        .name = "app", .name_length = 3, .bytes = app, .bytes_length = app_length, .requestedFunction = 2,
    };
    CHECK(WstnRuntimeLinkRequest_addModule(request, &root) == WstnWirRuntimeLinkStatus_OK);
    WstnRuntimeLinkSummary summary;
    CHECK(WstnRuntimeLinkRequest_link(request, NULL, 1, &summary, allocator) == NULL
        && summary.status == WstnWirRuntimeLinkStatus_MISSING_IMPORT);
    char name[64];
    uint32_t length;
    CHECK(WstnRuntimeLinkRequest_copyFailureText(request, WstnRuntimeLinkFailureText_PROVIDER, name, sizeof name,
        &length) && length == 8 && memcmp(name, "provider", length) == 0);

    WstnRuntimeModuleInput dependency = {
        .name = "provider", .name_length = 8, .bytes = provider, .bytes_length = provider_length, .requestedFunction = 1,
    };
    CHECK(WstnRuntimeLinkRequest_addModule(request, &dependency) == WstnWirRuntimeLinkStatus_OK);
    WstnRuntimeProgram *program = WstnRuntimeLinkRequest_link(request, NULL, 1, &summary, allocator);
    CHECK(program != NULL && summary.status == WstnWirRuntimeLinkStatus_OK);
    WstnRuntimeLinkRequest_destroy(request);
    CHECK(WstnRuntimeProgram_moduleCount(program) == 2);
    CHECK(WstnRuntimeProgram_copyModuleName(program, 0, name, sizeof name, &length)
        && length == 8 && memcmp(name, "provider", length) == 0);
    uint32_t app_index;
    CHECK(WstnRuntimeProgram_findModule(program, 0, &app_index) && app_index == 1);
    WstnWirRuntimeOwnershipStatus status;
    WstnRuntimeExecution *execution = WstnRuntimeProgram_createExecution(program, app_index, &status, allocator);
    CHECK(execution != NULL && status == WstnWirRuntimeOwnershipStatus_OK);
    WstnRuntimeDebugStop stopped = WstnRuntimeExecution_start(execution, 2, 0, NULL, allocator);
    CHECK(stopped.runtime.succeeded && stopped.runtime.returnValue == 43);
    WstnRuntimeExecution_destroy(execution);
    WstnRuntimeProgram_destroy(program);
    return 1;
}

int main(int argc, char **argv)
{
    if (argc != 5)
        return 2;
    uint8_t bytes[65536];
    size_t length = read_image(argv[2], bytes, sizeof bytes);
    WstnAllocator methods = {track_allocate, track_resize, track_release};
    struct Allocations allocations = {&methods, 0};
    if (!check_image(bytes, length, &allocations.methods) || allocations.live != 0)
        return 3;
    if (!check_metadata(bytes, length, &allocations.methods) || allocations.live != 0)
        return 4;
    if (!check_emission(argv[1], &allocations.methods) || allocations.live != 0
        || !check_emitter_declarations(&allocations.methods) || allocations.live != 0)
        return 5;
    if (!check_link(argv[3], argv[4], &allocations.methods) || allocations.live != 0)
        return 6;
    return 0;
}
