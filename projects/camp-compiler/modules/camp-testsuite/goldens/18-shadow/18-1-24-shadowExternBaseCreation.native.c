/* Native qualification companion for 18-1-24. After generating its C tree,
 * replace wstn_main.c with this file. In wstn_image0/main.c, replace calls to
 * malloc with probe_shadow_alloc and add this declaration before the includes:
 * #include <stddef.h>
 * extern void *probe_shadow_alloc(size_t);
 * Build the generated tree normally. Exit 0 checks base allocation failure,
 * shadow allocation failure, success, and QA-39's no-destructor case through
 * both inline new and the generated create wrapper. No NoDestructor_destroy
 * is supplied: importing one fails to link, and raw free of its static base
 * fails at run. The no-destructor base is deliberately not reclaimed.
 */
#include <stdlib.h>
#include <stdint.h>
struct View_ShadowData;
struct Native { void *shadow; };
extern struct View_ShadowData *View_create(int32_t);
extern void View_release(struct View_ShadowData *);
static int fail_base, fail_shadow, destroyed, installed;
void *Native_create(void) { return fail_base ? NULL : calloc(1, sizeof(struct Native)); }
void Native_destroy(void *p) { ++destroyed; free(p); }
void *Native_getShadow(void *p) { return ((struct Native *)p)->shadow; }
void Native_setShadow(void *p, void *v) { ++installed; ((struct Native *)p)->shadow = v; }
void *probe_shadow_alloc(size_t n) { return fail_shadow ? NULL : malloc((size_t)n); }
static struct Native no_destructor_storage;
void *NoDestructor_create(void) { return &no_destructor_storage; }
void *NoDestructor_getShadow(void *p) { return ((struct Native *)p)->shadow; }
void NoDestructor_setShadow(void *p, void *v) { ++installed; ((struct Native *)p)->shadow = v; }
extern int32_t noDestructorShadowFailure(void);
extern int32_t nativeShadowFailure(void);
extern void *NoDestructorView_create(void);
int main(void) {
    struct View_ShadowData *p;
    fail_base = 1;
    p = View_create(9);
    if (p || destroyed || installed) return 1;
    fail_base = 0; fail_shadow = 1;
    p = View_create(9);
    if (p || destroyed != 1 || installed) return 2;
    fail_shadow = 0;
    p = View_create(9);
    if (!p || destroyed != 1 || installed != 1) return 3;
    View_release(p);
    Native_destroy(p);
    if (destroyed != 2) return 4;
    fail_shadow = 1;
    if (nativeShadowFailure() != 1 || destroyed != 3 || installed != 1) return 5;
    if (noDestructorShadowFailure() != 1 || destroyed != 3 || installed != 1) return 6;
    if (NoDestructorView_create() != NULL || destroyed != 3 || installed != 1) return 7;
    return 0;
}
