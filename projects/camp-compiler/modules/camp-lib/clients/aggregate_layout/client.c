/* Uses the shared library `layout` through its generated header alone. The library gives the struct its field
   order; this client fills and reads the fields by name, so a library whose compiled layout differs from the
   header fails here. */
#include <stdio.h>
#include <string.h>
#include "layout.h"

int main(void)
{
	LayoutRecord record;
	LayoutRecord filled;
	memset(&record, 0, sizeof record);
	memset(&filled, 0, sizeof filled);
	record.validate = 1;
	record.total = 1234567890123;
	record.name = (void *)"abc";
	record.name_length = 3;
	record.count = 77;
	record.tag = 9;
	record.other = (void *)"yz";
	record.other_length = 2;
	if (Layout_check(&record) != 1) { printf("check rejected a record filled by C\n"); return 1; }
	Layout_fill(&filled);
	if (!filled.validate || filled.total != 1234567890123 || filled.name_length != 3 || memcmp(filled.name, "abc", 3) != 0
		|| filled.count != 77 || filled.tag != 9 || filled.other_length != 2 || memcmp(filled.other, "yz", 2) != 0) {
		printf("fill wrote a layout the header does not describe\n");
		return 2;
	}
	printf("ok\n");
	return 0;
}
