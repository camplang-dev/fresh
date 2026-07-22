#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include "ext_json_private.h"

void *__camp_test_malloc(uintptr_t size)
{
	return malloc(size);
}

typedef void (*CampTestFunction)(void **failure);
typedef const char *(*CampTestStringField)(void *failure);
typedef unsigned int (*CampTestLineField)(void *failure);
typedef struct CampTestCase CampTestCase;
struct CampTestCase
{
	const char *id;
	const char *skip_reason;
	int skipped;
	int valid;
	CampTestFunction function;
	CampTestStringField message;
	CampTestStringField sourcefile;
	CampTestLineField sourceline;
};

void testScalarViews(Assertion **failure);
static void camp_test_run_0(void **failure)
{
	Assertion *typed_failure = 0;
	testScalarViews(&typed_failure);
	*failure = typed_failure;
}
static const char *camp_test_message_0(void *failure)
{
	return ((Assertion *)failure)->message;
}
static const char *camp_test_sourcefile_0(void *failure)
{
	return ((Assertion *)failure)->sourcefile;
}
static unsigned int camp_test_sourceline_0(void *failure)
{
	return ((Assertion *)failure)->sourceline;
}
void testNestedContainers(Assertion **failure);
static void camp_test_run_1(void **failure)
{
	Assertion *typed_failure = 0;
	testNestedContainers(&typed_failure);
	*failure = typed_failure;
}
static const char *camp_test_message_1(void *failure)
{
	return ((Assertion *)failure)->message;
}
static const char *camp_test_sourcefile_1(void *failure)
{
	return ((Assertion *)failure)->sourcefile;
}
static unsigned int camp_test_sourceline_1(void *failure)
{
	return ((Assertion *)failure)->sourceline;
}
void testInvalidInputs(Assertion **failure);
static void camp_test_run_2(void **failure)
{
	Assertion *typed_failure = 0;
	testInvalidInputs(&typed_failure);
	*failure = typed_failure;
}
static const char *camp_test_message_2(void *failure)
{
	return ((Assertion *)failure)->message;
}
static const char *camp_test_sourcefile_2(void *failure)
{
	return ((Assertion *)failure)->sourcefile;
}
static unsigned int camp_test_sourceline_2(void *failure)
{
	return ((Assertion *)failure)->sourceline;
}
void testWriterCompactRoundTrip(Assertion **failure);
static void camp_test_run_3(void **failure)
{
	Assertion *typed_failure = 0;
	testWriterCompactRoundTrip(&typed_failure);
	*failure = typed_failure;
}
static const char *camp_test_message_3(void *failure)
{
	return ((Assertion *)failure)->message;
}
static const char *camp_test_sourcefile_3(void *failure)
{
	return ((Assertion *)failure)->sourcefile;
}
static unsigned int camp_test_sourceline_3(void *failure)
{
	return ((Assertion *)failure)->sourceline;
}
void testWriterPrettyAndUnescape(Assertion **failure);
static void camp_test_run_4(void **failure)
{
	Assertion *typed_failure = 0;
	testWriterPrettyAndUnescape(&typed_failure);
	*failure = typed_failure;
}
static const char *camp_test_message_4(void *failure)
{
	return ((Assertion *)failure)->message;
}
static const char *camp_test_sourcefile_4(void *failure)
{
	return ((Assertion *)failure)->sourcefile;
}
static unsigned int camp_test_sourceline_4(void *failure)
{
	return ((Assertion *)failure)->sourceline;
}

static const CampTestCase camp_tests[] =
{
	{ "testScalarViews", 0, 0, 1, camp_test_run_0, camp_test_message_0, camp_test_sourcefile_0, camp_test_sourceline_0 },
	{ "testNestedContainers", 0, 0, 1, camp_test_run_1, camp_test_message_1, camp_test_sourcefile_1, camp_test_sourceline_1 },
	{ "testInvalidInputs", 0, 0, 1, camp_test_run_2, camp_test_message_2, camp_test_sourcefile_2, camp_test_sourceline_2 },
	{ "testWriterCompactRoundTrip", 0, 0, 1, camp_test_run_3, camp_test_message_3, camp_test_sourcefile_3, camp_test_sourceline_3 },
	{ "testWriterPrettyAndUnescape", 0, 0, 1, camp_test_run_4, camp_test_message_4, camp_test_sourcefile_4, camp_test_sourceline_4 },
};
static const int camp_test_count = 5;

static void camp_write_event_string(FILE *file, const char *text)
{
	if (text == 0)
		return;
	for (const char *current = text; *current != 0; current++)
	{
		switch (*current)
		{
			case '\\': fputs("\\\\", file); break;
			case '\n': fputs("\\n", file); break;
			case '\r': fputs("\\r", file); break;
			case '\t': fputs("\\t", file); break;
			default: fputc(*current, file); break;
		}
	}
}

static void camp_record_simple(FILE *file, const CampTestCase *test, int index, const char *outcome, double duration_ms)
{
	if (file != 0)
		fprintf(file, "%s\t%d\t%.3f\n", outcome, index, duration_ms);
	else
		printf("%s: %s\n", outcome, test->id);
}

static void camp_record_failure(FILE *file, const CampTestCase *test, int index, double duration_ms, void *failure)
{
	const char *message = test->message == 0 ? "" : test->message(failure);
	const char *sourcefile = test->sourcefile == 0 ? "" : test->sourcefile(failure);
	unsigned int sourceline = test->sourceline == 0 ? 0 : test->sourceline(failure);
	if (file != 0)
	{
		fprintf(file, "failed\t%d\t%.3f\t", index, duration_ms);
		camp_write_event_string(file, message);
		fputc('\t', file);
		camp_write_event_string(file, sourcefile);
		fprintf(file, "\t%u\n", sourceline);
		return;
	}
	printf("failed: %s\n", test->id);
	printf("  at %s:%u %s\n", sourcefile == 0 ? "" : sourcefile, sourceline, message == 0 ? "" : message);
}

static double camp_elapsed_ms(clock_t start)
{
	return ((double)(clock() - start) * 1000.0) / (double)CLOCKS_PER_SEC;
}

int main(int argc, char **argv)
{
	FILE *camp_events = 0;
	if (argc > 1)
	{
		camp_events = fopen(argv[1], "wb");
		if (camp_events == 0)
		{
			fprintf(stderr, "camp test: could not open result event file\n");
			return 2;
		}
	}
	int failed = 0;
	for (int i = 0; i < camp_test_count; i++)
	{
		const CampTestCase *test = &camp_tests[i];
		clock_t start = clock();
		if (test->skipped)
		{
			camp_record_simple(camp_events, test, i, "skipped", camp_elapsed_ms(start));
			continue;
		}
		if (!test->valid || test->function == 0)
		{
			camp_record_simple(camp_events, test, i, "invalid", camp_elapsed_ms(start));
			failed++;
			continue;
		}
		void *failure = 0;
		test->function(&failure);
		double duration_ms = camp_elapsed_ms(start);
		if (failure != 0)
		{
			camp_record_failure(camp_events, test, i, duration_ms, failure);
			failed++;
			continue;
		}
		camp_record_simple(camp_events, test, i, "passed", duration_ms);
	}
	if (camp_events != 0)
		fclose(camp_events);
	return failed == 0 ? 0 : 1;
}
