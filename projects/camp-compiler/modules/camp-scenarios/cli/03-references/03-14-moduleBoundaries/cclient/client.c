#include "carchive.h"
#include <stdint.h>
#include <stdio.h>

static int32_t twice(int32_t value)
{
    return value * 2;
}

int main(void)
{
    if (CEngine_counter != 7 || CArchive_apply(twice, 5) != 24)
        return 1;
    CEngine_counter = 9;
    if (CArchive_apply(twice, 2) != 22 || CEngine_next(1) != 10)
        return 2;
    puts("C client: shared names, imported data and callback passed");
    return 0;
}
