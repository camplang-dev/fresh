#include "provider.h"
#include <stdio.h>

int main(void)
{
    ValueCounter value = {0};
    HiddenImpl hidden = {0};
    Inherited inherited = {0};
    printf("%d %d %d %d\n", (int)ValueCounter_IValue->value(&value),
        (int)HiddenImpl_IValue->value(&hidden), (int)Inherited_IValue->value(&inherited),
        (int)Inherited_IChild->other(&inherited));
    return 0;
}
