#include <stdint.h>
#include <stddef.h>

#if defined(_WIN32)
#define WSTN_EXPORT __declspec(dllexport)
#define WSTN_HOST_ARCH ((sizeof(void *) == 8) ? 2u : 1u)
#else
#define WSTN_EXPORT __attribute__((visibility("default")))
#if defined(__aarch64__) || defined(__arm64__)
#define WSTN_HOST_ARCH 3u
#elif defined(__x86_64__) || defined(__amd64__)
#define WSTN_HOST_ARCH 2u
#else
#define WSTN_HOST_ARCH 1u
#endif
#endif

#ifndef WSTN_FIXTURE_KIND
#define WSTN_FIXTURE_KIND 0
#endif

typedef struct WstnFixtureEntity
{
	uint32_t struct_size;
	uint32_t kind;
	const char *name;
	uint32_t name_length;
	const char *subject;
	uint32_t subject_length;
	const char *dimension;
	uint32_t dimension_length;
	uint32_t semantic_key;
	uint32_t flags;
} WstnFixtureEntity;

typedef struct WstnFixtureSpecEntry
{
	uint32_t struct_size;
	uint32_t kind;
	const char *spec;
	uint32_t spec_length;
	const char *destination;
	uint32_t destination_length;
	const char *target;
	uint32_t target_length;
	const char *guard;
	uint32_t guard_length;
	const char *spelling;
	uint32_t spelling_length;
	uint32_t plan_key;
	uint32_t flags;
} WstnFixtureSpecEntry;

typedef struct WstnFixtureDescriptor
{
	uint32_t struct_size;
	uint32_t abi_version;
	uint32_t host_architecture;
	uint32_t reserved;
	const char *identity;
	uint32_t identity_length;
	const WstnFixtureEntity *entities;
	uint32_t entity_count;
	void (*probe)(void);
	void (*runtime_convert)(void);
	void (*invoke_ffi)(void);
	void (*compile_and_link)(void);
	const WstnFixtureSpecEntry *spec_entries;
	uint32_t spec_entry_count;
} WstnFixtureDescriptor;

static uint32_t fixture_ok(void)
{
	return 0;
}

static uint32_t fixture_fail(void)
{
	return 41;
}

static uint32_t fixture_runtime_convert(uint32_t plan_key, const void *request, void *result)
{
	(void)plan_key;
	(void)request;
	(void)result;
	return 4;
}

static uint32_t fixture_invoke_ffi(uint32_t plan_key, const void *request, void *result)
{
	(void)plan_key;
	(void)request;
	(void)result;
	return 4;
}

#if WSTN_FIXTURE_KIND == 8
enum
{
	fixture_fact = 1,
	fixture_type_spec = 2,
	fixture_call_spec = 3,
	fixture_pointer_only = 1,
	fixture_no_op = 0x40000000,
	fixture_require_const = 0x10,
	fixture_forbid_volatile = 0x80
};

static const WstnFixtureEntity fixture_entities[] = {
	{ sizeof(WstnFixtureEntity), fixture_fact, "EXT_FIXTURE", sizeof("EXT_FIXTURE") - 1, NULL, 0, NULL, 0, 0, 0 },
	{ sizeof(WstnFixtureEntity), fixture_type_spec, "_fixture_type", sizeof("_fixture_type") - 1, NULL, 0, NULL, 0, 4101, 0 },
	{ sizeof(WstnFixtureEntity), fixture_call_spec, "_fixture_call", sizeof("_fixture_call") - 1, NULL, 0, NULL, 0, 4102, 0 },
	{ sizeof(WstnFixtureEntity), fixture_type_spec, "_fixture_const", sizeof("_fixture_const") - 1,
		NULL, 0, NULL, 0, 4103, fixture_pointer_only },
};

static const WstnFixtureSpecEntry fixture_spec_entries[] = {
	{ sizeof(WstnFixtureSpecEntry), 1, "_fixture_const", sizeof("_fixture_const") - 1, NULL, 0, NULL, 0,
		"OS_WINDOWS", sizeof("OS_WINDOWS") - 1, NULL, 0, 4104,
		fixture_no_op | fixture_require_const | fixture_forbid_volatile },
	/* A call specification of the extension's own, which its FFI hook calls with the key 4102. */
	{ sizeof(WstnFixtureSpecEntry), 2, "_fixture_call", sizeof("_fixture_call") - 1, NULL, 0, NULL, 0,
		"OS_WINDOWS", sizeof("OS_WINDOWS") - 1, NULL, 0, 4102, 0 },
};
#else
static const WstnFixtureEntity fixture_entities[] = {
	{ sizeof(WstnFixtureEntity), 1, "EXT_FIXTURE", 11, NULL, 0, NULL, 0, 1, 0 },
	{ sizeof(WstnFixtureEntity), 2, "_fixture", 8, NULL, 0, NULL, 0, 2, 0 },
	{ sizeof(WstnFixtureEntity), 3, "_fixturecall", 12, NULL, 0, NULL, 0, 3, 0 },
	{ sizeof(WstnFixtureEntity), 4, "fixture-target", 14, NULL, 0, NULL, 0, 4, 0 },
};

/* The convention 1 is CDECL. */
static const WstnFixtureSpecEntry fixture_spec_entries[] = {
	{ sizeof(WstnFixtureSpecEntry), 2, "_cdecl", 6, NULL, 0, "fixture-target", 14, "!OS_WINDOWS", 11, NULL, 0, 5, 1 },
};
#endif

#if WSTN_FIXTURE_KIND != 7
WSTN_EXPORT uint32_t Wstn_registerTargetExtension(
	uint32_t host_abi_version,
	uint32_t host_architecture,
	WstnFixtureDescriptor *descriptor)
{
	(void)host_abi_version;
	(void)host_architecture;
	descriptor->struct_size = sizeof(WstnFixtureDescriptor);
	descriptor->abi_version = WSTN_FIXTURE_KIND == 1 ? 99u : 2u;
	descriptor->host_architecture = WSTN_FIXTURE_KIND == 6
		? (WSTN_HOST_ARCH == 3u ? 2u : 3u)
		: WSTN_HOST_ARCH;
	static const char catalog_identity[] = "camp.target.fixture";
	static const char fixture_identity[] = "ext.fixture.valid";
	descriptor->identity = WSTN_FIXTURE_KIND == 8 ? catalog_identity : fixture_identity;
	descriptor->identity_length = WSTN_FIXTURE_KIND == 8 ? sizeof(catalog_identity) - 1 : sizeof(fixture_identity) - 1;
	descriptor->entities = fixture_entities;
	descriptor->entity_count = WSTN_FIXTURE_KIND == 5 ? UINT32_MAX
		: (uint32_t)(sizeof(fixture_entities) / sizeof(fixture_entities[0]));
	descriptor->probe = WSTN_FIXTURE_KIND == 3
		? NULL
		: (void (*)(void))(WSTN_FIXTURE_KIND == 4 ? fixture_fail : fixture_ok);
	descriptor->runtime_convert = (void (*)(void))fixture_runtime_convert;
	descriptor->invoke_ffi = (void (*)(void))fixture_invoke_ffi;
	descriptor->compile_and_link = (void (*)(void))fixture_ok;
	descriptor->spec_entries = fixture_spec_entries;
	descriptor->spec_entry_count = (uint32_t)(sizeof(fixture_spec_entries) / sizeof(fixture_spec_entries[0]));
	if (WSTN_FIXTURE_KIND == 2)
		descriptor->struct_size = 16;
	return 0;
}
#endif
