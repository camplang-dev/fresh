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
    ShapesBox box = {0};
    Drum drum = {0};
    Gauge gauge = {0};
    printf("%d %d %d\n", (int)ShapesBox_ShapesISided->sides(&box), (int)Drum_IValue->value(&drum),
        (int)Gauge_IPulse->beat(&gauge));
    return 0;
}
