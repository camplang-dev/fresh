/* Calls every delegate form, a `const void*` parameter and a by-value struct through the generated header only. */
#include <stdint.h>
#include <stdio.h>
#include "delegates.h"

static int calls = 0;

static uint32_t count_bytes(void *context, const char *text, uintptr_t length)
{
	(void)text;
	if (context != NULL)
		++*(int *)context;
	return (uint32_t)length;
}

static int32_t add_ints(void *context, int32_t a, int32_t b)
{
	if (context != NULL)
		++*(int *)context;
	return a + b;
}

static int32_t compare_ints(const void *left, const void *right)
{
	return *(const int32_t *)left - *(const int32_t *)right;
}

static uintptr_t failing_writer(void *context, const char *text, uintptr_t length, DgIoError *error)
{
	(void)context;
	(void)text;
	*error = DgIoError_FAILED;
	return length + 1u;
}

static void out_value(void *context, int32_t *value, int32_t more)
{
	(void)context;
	*value = 40 + more;
}

static int32_t optional_value(void *context, int32_t value, uint8_t value_specified, const char *text,
	uintptr_t text_length, uint8_t text_specified)
{
	(void)context;
	(void)text;
	return value_specified && text_specified ? value + (int32_t)text_length : -1;
}

int main(void)
{
	int failures = 0;
	DgSink sink = { count_bytes, &calls, 7 };
	DgPlain plain = { 1, 2 };
	DgPlain made;
	uint32_t data[1] = { 10 };
	DgStatus status = DgStatus_OK;
	DgIoError error = DgIoError_NONE;
	int32_t left = 1;
	int32_t right = 2;
	void *context = NULL;
	DgCharWriter writer;
	DgAdder adder;
	uint32_t (*use_const)(const uint32_t *, const char *, uintptr_t) = Dg_useConst;

	failures += Dg_useNamed(count_bytes, &calls, "abc", 3) != 3;
	failures += Dg_useInline(count_bytes, &calls, "abcd", 4) != 4;
	failures += Dg_useAdder(add_ints, &calls, 2, 3) != 5;
	failures += Dg_useSinkPtr(&sink, "ab", 2) != 2;
	failures += Dg_useSinkValue(sink, "a", 1) != 1;
	writer = Dg_makeNamed(&context);
	failures += writer(context, "abcde", 5) != 5;
	writer = Dg_makeInline(&context);
	failures += writer(context, "abcdef", 6) != 6;
	adder = Dg_makeAdder(&context);
	failures += adder(context, 3, 4) != 7;
	failures += Dg_callSinkLocal(9) != 3;
	failures += Dg_callWriter(failing_writer, NULL, "xy", 2, &error) != 3 || error != DgIoError_FAILED;
	failures += Dg_callOut(out_value, NULL) != 41;
	failures += Dg_takeOpt(optional_value, NULL) != 0;
	failures += Dg_plainByValue(plain, 3) != 6;
	made = Dg_makePlain(4, 5);
	failures += made.a != 4 || made.b != 5;
	DgHandle handle = Dg_nextHandle(41u);
	DgTagged tagged = Dg_makeTagged(handle);
	failures += handle != 42u || tagged.status != DgStatus_BAD || tagged.handle != 42u;
	Dg_fillStatus(&status);
	failures += status != DgStatus_BAD;
	failures += use_const(data, "lbl", 3) != 13;
	failures += Dg_useFn(compare_ints, &left, &right) != -1;
	printf("%s calls=%d failures=%d\n", failures == 0 ? "ok" : "FAILED", calls, failures);
	return failures;
}
