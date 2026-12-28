#include "provider.h"
#include <stdio.h>

int main(void)
{
    fill();
    printf("%d %d %d %d %d %d %d\n", (int)items[0], (int)items_length, (int)maybe, (int)maybe_specified,
        (int)rest[0], (int)rest_length, (int)rest_specified);
    /* The library reads each component from the same storage. */
    items_length = 1;
    maybe = 3;
    printf("%d\n", (int)seen());
    return count != 0 || count_context != 0;
}
