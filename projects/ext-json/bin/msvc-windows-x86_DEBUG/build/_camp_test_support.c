#include "ext_json_private.h"

/* Private file declarations. */
void *__camp_test_malloc(uintptr_t size);

void assert(bool condition, const char *message, const char *sourcefile, uint32_t sourceline, Assertion **assertion)
{
	if (!condition)
	{
		fail(message, sourcefile, sourceline, assertion);
	}
	if (((*assertion) != 0))
	{
		return;
	}
}

void fail(const char *message, const char *sourcefile, uint32_t sourceline, Assertion **assertion)
{
	Assertion *created = (Assertion *)(__camp_test_malloc(sizeof(Assertion)));
	if ((created != NULL))
	{
		created->message = message;
		created->sourcefile = sourcefile;
		created->sourceline = sourceline;
	}
	{
		(*assertion) = created;
		return;
	}
}

