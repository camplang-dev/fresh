/* The C classes that app.camp extends. Each operation prints, so the program's output shows what ran. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

struct Foreign { int32_t x; void *extra; };

static int created, destroyed;

void note(int32_t what, int32_t value)
{
	printf("note %d %d\n", (int)what, (int)value);
	fflush(stdout);
}

/* A negative argument is refused. */
void *Foreign_create(int32_t x)
{
	struct Foreign *object;
	printf("create %d\n", (int)x);
	fflush(stdout);
	if (x < 0)
		return NULL;
	object = malloc(sizeof *object);
	object->x = x;
	object->extra = NULL;
	++created;
	return object;
}

void Foreign_destroy(void *object)
{
	printf("destroy %d\n", (int)((struct Foreign *)object)->x);
	fflush(stdout);
	++destroyed;
	free(object);
}

int32_t Foreign_value(void *object)
{
	return ((struct Foreign *)object)->x;
}

/* The slot a `shadow` class keeps its data in. */
void *Foreign_getExtra(void *object)
{
	return ((struct Foreign *)object)->extra;
}

void Foreign_setExtra(void *object, void *data)
{
	((struct Foreign *)object)->extra = data;
}

/* Succeeds once, then fails. */
void *Plain_create(void)
{
	static int calls;
	return ++calls > 1 ? NULL : Foreign_create(9);
}

void Plain_destroy(void *object)
{
	Foreign_destroy(object);
}

int32_t live(void)
{
	return created - destroyed;
}
