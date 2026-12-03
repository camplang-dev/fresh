/* Native qualification companion for 18-1-24. After generating its C tree,
 * replace wstn_main.c with this file. In wstn_image0/main.c, replace calls to
 * malloc/free with probe_shadow_alloc/probe_shadow_free and add these declarations:
 * #include <stddef.h>
 * extern void *probe_shadow_alloc(size_t);
 * extern void probe_shadow_free(void *);
 * Build the generated tree normally. Exit 0 checks base allocation failure,
 * shadow allocation failure, success, and a base with no destructor through
 * both inline new and the generated create wrapper. Shadow storage is allocated
 * before native create; base failure frees it. No NoDestructor_destroy is supplied.
 */
#include <stdlib.h>
#include <stdint.h>
struct View_ShadowData;
struct Native { void *shadow; };
extern struct View_ShadowData *View_create(int32_t);
extern void View_release(struct View_ShadowData *);
static int fail_base, fail_shadow, created, destroyed, installed, allocated, released;
static void *shadow_storage;
void *Native_create(void) {
    ++created;
    if (!shadow_storage) abort();
    /* Storage must already be zero when the native constructor runs. */
    if (*(unsigned char *)shadow_storage) abort();
    return fail_base ? NULL : calloc(1, sizeof(struct Native));
}
void Native_destroy(void *p) { ++destroyed; free(p); }
void *Native_getShadow(void *p) { return ((struct Native *)p)->shadow; }
void Native_setShadow(void *p, void *v) { ++installed; ((struct Native *)p)->shadow = v; }
void *probe_shadow_alloc(size_t n) {
    ++allocated;
    shadow_storage = fail_shadow ? NULL : malloc(n);
    if (shadow_storage) {
        size_t i;
        for (i = 0; i < n; ++i) ((unsigned char *)shadow_storage)[i] = 0x7f;
    }
    return shadow_storage;
}
void probe_shadow_free(void *p) {
    if (p != shadow_storage) abort();
    ++released;
    free(p);
    shadow_storage = NULL;
}
static struct Native no_destructor_storage;
void *NoDestructor_create(void) {
    ++created;
    if (!shadow_storage || *(unsigned char *)shadow_storage) abort();
    return fail_base ? NULL : &no_destructor_storage;
}
void *NoDestructor_getShadow(void *p) { return ((struct Native *)p)->shadow; }
void NoDestructor_setShadow(void *p, void *v) { ++installed; ((struct Native *)p)->shadow = v; }
extern int32_t noDestructorShadowFailure(void);
extern int32_t nativeShadowFailure(void);
extern void *NoDestructorView_create(void);
int main(void) {
    struct View_ShadowData *p;
    fail_base = 1;
    p = View_create(9);
    if (p || created != 1 || destroyed || installed || allocated != 1 || released != 1) return 1;
    fail_base = 0; fail_shadow = 1;
    p = View_create(9);
    if (p || created != 1 || destroyed || installed || allocated != 2 || released != 1) return 2;
    fail_shadow = 0;
    p = View_create(9);
    if (!p || created != 2 || destroyed || installed != 1 || allocated != 3 || released != 1) return 3;
    View_release(p);
    Native_destroy(p);
    if (destroyed != 1 || released != 2) return 4;
    fail_shadow = 1;
    if (nativeShadowFailure() != 1 || created != 2 || destroyed != 1 || installed != 1) return 5;
    if (noDestructorShadowFailure() != 1 || created != 2 || destroyed != 1 || installed != 1) return 6;
    if (NoDestructorView_create() != NULL || created != 2 || destroyed != 1 || installed != 1) return 7;
    fail_base = 1; fail_shadow = 0;
    if (nativeShadowFailure() != 1 || created != 3 || released != 3) return 8;
    if (noDestructorShadowFailure() != 1 || created != 4 || released != 4) return 9;
    if (NoDestructorView_create() != NULL || created != 5 || released != 5) return 10;
    if (destroyed != 1 || installed != 1 || allocated != 9) return 11;
    return 0;
}
