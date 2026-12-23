#include "lib.h"
#include <stdio.h>

/* An abstract class has no creation entry: the header declares none, so a client may use the names. */
static int Shape_create;
static int Middle_create;

int main(void)
{
    Square *square = Square_create();
    if (square == 0)
        return 1;
    puts("C client: the concrete class is created, the abstract ones have no create");
    return Shape_create + Middle_create;
}
