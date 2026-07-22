#ifndef EXT_JSON_PRIVATE_H_
#define EXT_JSON_PRIVATE_H_

#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include "std_api.h"

#include <stdint.h>

/* Forward declarations. */
typedef struct JsonView JsonView;
typedef struct JsonProperty JsonProperty;
typedef struct JsonWriter JsonWriter;
typedef struct JsonWriterFrame JsonWriterFrame;
typedef struct JsonScanResult JsonScanResult;
typedef struct JsonPropertyScanResult JsonPropertyScanResult;
typedef struct elementsIter elementsIter;
typedef struct propertiesIter propertiesIter;

/* Enums. */
typedef uint32_t JsonType;
#define JsonType_NONE ((JsonType)0)
#define JsonType_NULL ((JsonType)1)
#define JsonType_BOOL ((JsonType)2)
#define JsonType_NUMBER ((JsonType)3)
#define JsonType_STRING ((JsonType)4)
#define JsonType_ARRAY ((JsonType)5)
#define JsonType_OBJECT ((JsonType)6)
#define JsonType_ERROR ((JsonType)7)
typedef uint8_t JsonFormat;
#define JsonFormat_COMPACT ((JsonFormat)0)
#define JsonFormat_SPACES_1 ((JsonFormat)1)
#define JsonFormat_SPACES_2 ((JsonFormat)2)
#define JsonFormat_SPACES_3 ((JsonFormat)3)
#define JsonFormat_SPACES_4 ((JsonFormat)4)
#define JsonFormat_TABS ((JsonFormat)16)
#define JsonFormat_CRLF ((JsonFormat)32)
typedef uint8_t JsonWriterContainer;
#define JsonWriterContainer_NONE ((JsonWriterContainer)0)
#define JsonWriterContainer_ARRAY ((JsonWriterContainer)1)
#define JsonWriterContainer_OBJECT ((JsonWriterContainer)2)

/* Newtypes. */

/* Layouts. */
struct JsonView
{
	const char *range;
	uintptr_t range_length;
};
struct JsonProperty
{
	const char *range;
	uintptr_t range_length;
};
struct JsonWriterFrame
{
	JsonWriterContainer container;
	uintptr_t count;
	bool expectingValue;
};
struct JsonWriter
{
	bool (* writeTo)(void *arg0, uintptr_t *arg1, char *arg2, uintptr_t arg3);
	void *writeTo_context;
	JsonFormat format;
	JsonWriterFrame stack[32];
	uintptr_t depth;
};
struct JsonScanResult
{
	JsonType type;
	const char *span;
	uintptr_t span_length;
	uintptr_t consumed;
};
struct JsonPropertyScanResult
{
	bool valid;
	const char *span;
	uintptr_t span_length;
	const char *name;
	uintptr_t name_length;
	const char *value;
	uintptr_t value_length;
	uintptr_t consumed;
};
struct elementsIter
{
	int32_t __state;
	JsonView __iter_this;
	const char *value;
	uintptr_t value_length;
	uintptr_t index;
	uintptr_t i;
	const char *itemRange;
	uintptr_t itemRange_length;
	JsonScanResult result;
	uintptr_t nextIndex;
	const char *errorRange;
	uintptr_t errorRange_length;
};
struct propertiesIter
{
	int32_t __state;
	JsonView __iter_this;
	const char *value;
	uintptr_t value_length;
	uintptr_t index;
	uintptr_t i;
	const char *propertyRange;
	uintptr_t propertyRange_length;
	JsonPropertyScanResult result;
	uintptr_t nextIndex;
	const char *errorRange;
	uintptr_t errorRange_length;
};

/* Function declarations. */
const char *JsonView_span(JsonView *this, uintptr_t *result_length);
JsonType JsonView_getType(const JsonView *this);
bool JsonView_isNull(JsonView *this);
bool JsonView_isTrue(JsonView *this);
bool JsonView_isFalse(JsonView *this);
double JsonView_asDouble(JsonView *this);
bool JsonView_asBool(JsonView *this);
int32_t JsonView_asInt(JsonView *this);
const char *JsonView_asStringEscaped(JsonView *this, uintptr_t *result_length);
elementsIter JsonView_elements(JsonView this);
propertiesIter JsonView_properties(JsonView this);
const char *JsonProperty_span(JsonProperty *this, uintptr_t *result_length);
const char *JsonProperty_getNameEscaped(const JsonProperty *this, uintptr_t *result_length);
JsonView JsonProperty_getValue(const JsonProperty *this);
void JsonWriter_writeNull(JsonWriter *this);
void JsonWriter_writeInt(JsonWriter *this, int32_t value);
void JsonWriter_writeBool(JsonWriter *this, bool value);
void JsonWriter_writeDouble(JsonWriter *this, double value);
void JsonWriter_writeCharArray(JsonWriter *this, const char *value, uintptr_t value_length);
void JsonWriter_writeString(JsonWriter *this, const char *value);
void JsonWriter_writeEscaped(JsonWriter *this, const char *value, uintptr_t value_length);
void JsonWriter_writeArrayStart(JsonWriter *this);
void JsonWriter_writeArrayEnd(JsonWriter *this);
void JsonWriter_writeObjectStart(JsonWriter *this);
void JsonWriter_writeObjectEnd(JsonWriter *this);
void JsonWriter_writeName(JsonWriter *this, const char *name, uintptr_t name_length);
void JsonWriter_writeNameEscaped(JsonWriter *this, const char *name, uintptr_t name_length);
void JsonWriter_writeJsonView(JsonWriter *this, JsonView value);
void JsonWriter_op_initnew(JsonWriter *this, CharWriter writeTo, void *writeTo_context, JsonFormat format);
JsonWriter *JsonWriter_create(CharWriter writeTo, void *writeTo_context, JsonFormat format);
const char *CharArray_unescapedCopy(const char *this, uintptr_t this_length, Allocator **allocator);
uintptr_t CharArray_unescapedFormat(const char *this, uintptr_t this_length, char *buffer, uintptr_t buffer_length);
bool elementsIter_next(elementsIter *this, JsonView *current);
void elementsIter_destroy(elementsIter *this);
bool elementsIter_iter(void *ctx, JsonView *current);
bool propertiesIter_next(propertiesIter *this, JsonProperty *current);
void propertiesIter_destroy(propertiesIter *this);
bool propertiesIter_iter(void *ctx, JsonProperty *current);

/* Object declarations. */


extern uint64_t __camp_coverage_ext_json_counters[];
void __camp_coverage_ext_json_touch(void);

#endif
