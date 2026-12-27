/* MSVC's own 32-bit __fastcall code, which Waystone's call stubs and callback trampolines are checked against. */
#pragma optimize("gsy", on) /* esp-relative locals, so that a callee which leaves the stack wrong shows */

typedef struct { int a; } Small;
typedef struct { int a, b, c; } Big;
typedef struct { int a, b; } Pair;

static int __fastcall fc_none(void) { return 17; }
static int __fastcall fc_one(int a) { return a + 1; }
static int __fastcall fc_order(int a, int b, int c, int d) { return a * 1000 + b * 100 + c * 10 + d; }
static int *__fastcall fc_pointer(int *base, int index, int extra) { return base + index + extra; }

/* The two registers take `a` and `b`; the 64-bit values are on the stack and take neither. */
static long long __fastcall fc_mixed(long long wide, int a, int b, int c, long long other, int d)
{
	return wide + a * 10 + b * 100 + c * 1000 + other * 10000 + d * 100000;
}

__declspec(dllexport) void *wstn_fixture_function(int which)
{
	switch (which)
	{
		case 0: return (void *)fc_none;
		case 1: return (void *)fc_one;
		case 2: return (void *)fc_order;
		case 3: return (void *)fc_pointer;
		case 4: return (void *)fc_mixed;
		default: return 0;
	}
}

/* Each caller returns how many of its calls came back wrong. */
typedef int (__fastcall *Order)(int, int, int, int);
typedef long long (__fastcall *Floats)(float, int, long long, Small, int, double, int);
typedef Big (__fastcall *MakeBig)(int, int, int);
typedef Pair (__fastcall *MakePair)(int, int);
typedef int (__fastcall *One)(int);
typedef int (__fastcall *None)(void);

__declspec(dllexport) int wstn_call_order(Order call)
{
	int bad = 0, i;
	for (i = 0; i < 128; i++)
		bad += call(i, 2, 3, 4) != i * 1000 + 234;
	return bad;
}

__declspec(dllexport) int wstn_call_floats(Floats call)
{
	Small small = { 4 };
	int bad = 0, i;
	for (i = 0; i < 128; i++)
		bad += call(1.5f, 2, 3, small, 5, 2.5, 6) != 6554323;
	return bad;
}

__declspec(dllexport) int wstn_call_big(MakeBig call)
{
	int bad = 0, i;
	for (i = 0; i < 128; i++)
	{
		Big made = call(i, 2, 3);
		bad += made.a != i || made.b != 2 || made.c != 3;
	}
	return bad;
}

__declspec(dllexport) int wstn_call_pair(MakePair call)
{
	int bad = 0, i;
	for (i = 0; i < 128; i++)
	{
		Pair made = call(i, 7);
		bad += made.a != 7 || made.b != i;
	}
	return bad;
}

__declspec(dllexport) int wstn_call_one(One call)
{
	int bad = 0, i;
	for (i = 0; i < 128; i++)
		bad += call(i) != i + 1;
	return bad;
}

__declspec(dllexport) int wstn_call_none(None call)
{
	int bad = 0, i;
	for (i = 0; i < 128; i++)
		bad += call() != 17;
	return bad;
}
