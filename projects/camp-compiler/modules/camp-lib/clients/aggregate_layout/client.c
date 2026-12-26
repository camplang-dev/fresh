/* Uses the shared library `layout` through its generated header alone. The library gives the struct its field
   order; this client fills and reads the fields by name, so a library whose compiled layout differs from the
   header fails here. */
#include <stdio.h>
#include <string.h>
#include "layout.h"

/* A table that C fills: the table of a base is a member with the base's name, and the shared base is in both. */
static int32_t one(void *self) { return *(const int *)self; }
static int32_t two(void *self) { return *(const int *)self + 1; }

static int32_t doubled(int32_t value) { return value * 2; }
static int32_t scaled(void *self, int32_t scale) { return *(LayoutTicket *)self * scale; }

int main(void)
{
	LayoutRecord record;
	LayoutRecord filled;
	memset(&record, 0, sizeof record);
	memset(&filled, 0, sizeof filled);
	record.validate = 1;
	record.total = 1234567890123;
	record.name = "abc";
	record.name_length = 3;
	record.count = 77;
	record.tag = 9;
	record.other = "yz";
	record.other_length = 2;
	if (Layout_check(&record) != 1) { printf("check rejected a record filled by C\n"); return 1; }
	Layout_fill(&filled);
	if (!filled.validate || filled.total != 1234567890123 || filled.name_length != 3 || memcmp(filled.name, "abc", 3) != 0
		|| filled.count != 77 || filled.tag != 9 || filled.other_length != 2 || memcmp(filled.other, "yz", 2) != 0) {
		printf("fill wrote a layout the header does not describe\n");
		return 2;
	}
	/* A typed data pointer is read by element; a `void *` field would not compile here. */
	if (filled.name[1] != 'b' || *filled.other != 'y') {
		printf("a slice field is not read through its element type\n");
		return 3;
	}
	/* The witness of an interface with one member is a table too, also when that member is the destructor. */
	LayoutGauge *gauge = LayoutGauge_create(41);
	if (Layout_readIt(gauge, Layout_LayoutGauge_LayoutReading) != 41) {
		printf("a one-method witness table was not read as a table\n");
		return 4;
	}
	Layout_dropIt(gauge, Layout_LayoutGauge_LayoutDropping);
	if (Layout_droppedCount() != 1) {
		printf("a destructor-only witness table did not destroy its object\n");
		return 5;
	}
	/* An enum value's own `@symbol` is its whole C name; another value is named after the enum. */
	if (Layout_easy() != DIFFICULTY_EASY || Layout_isHard(Difficulty_HARD) != 1) {
		printf("an enum value has the wrong C name or value\n");
		return 6;
	}
	{
		int item = 1;
		Both table = {
			.Hill = { .Root = { .root = one, .twice = two }, .hill = two },
			.Vale = { .Root = { .root = one, .twice = two }, .vale = two },
			.both = two,
			.last = one
		};
		if (Layout_useBoth(&item, &table) != 23 * 1000 + 2 * 100 + 2 * 10 + 1) {
			printf("a table filled by C was not read as the header describes it\n");
			return 7;
		}
	}
	{
		/* The header has every exported declaration, also those that no function uses. */
		LayoutTicket ticket = 6;
		LayoutHandle handle = &ticket;
		LayoutDoubler doubler = doubled;
		LayoutMeter meter = { scaled };
		char lines[Layout_LIMIT];
		Priority priority = Priority_URGENT;
		if (sizeof lines != 40 || Layout_RATIO != 0.25 || strcmp(Layout_TITLE, "a \"b\"") != 0
			|| Layout_WORDS != 2 * sizeof(void *) || sizeof Layout_WORDS != sizeof(size_t) || Layout_FIRST != priority
			|| doubler(*(LayoutTicket *)handle) != 12 || meter.measure(handle, 3) != 18) {
			printf("an unused declaration is wrong in the header\n");
			return 8;
		}
	}
	printf("ok\n");
	return 0;
}
