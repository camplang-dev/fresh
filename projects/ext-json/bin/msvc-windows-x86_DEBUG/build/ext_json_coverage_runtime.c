#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

uint64_t __camp_coverage_ext_json_counters[419] = {0};
static const unsigned int __camp_coverage_counter_count = 419u;

static void __camp_coverage_write_file(const char *path)
{
	if (path == 0 || path[0] == 0)
		return;
	FILE *file = fopen(path, "wb");
	if (file == 0)
		return;
	fprintf(file, "v,1\n");
	for (unsigned int i = 0; i < __camp_coverage_counter_count; i++)
		fprintf(file, "r,%u,%llu\n", i, (unsigned long long)__camp_coverage_ext_json_counters[i]);
	fclose(file);
}

static void __camp_coverage_write_at_exit(void)
{
	__camp_coverage_write_file(getenv("CAMP_COVERAGE_COUNTS_EXT_JSON"));
}

void __camp_coverage_ext_json_touch(void)
{
	static int registered = 0;
	if (!registered)
	{
		registered = 1;
		atexit(__camp_coverage_write_at_exit);
	}
}