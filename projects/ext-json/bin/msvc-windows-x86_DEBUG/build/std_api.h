#ifndef STD_API_H_
#define STD_API_H_

#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>

typedef struct Allocator Allocator;
typedef struct HeapAllocator HeapAllocator;
typedef struct Assertion Assertion;
typedef struct Console Console;
typedef struct FileOptions FileOptions;
typedef struct HashPolicy HashPolicy;
typedef struct HashMap HashMap;
typedef struct HashSet HashSet;
typedef struct List List;
typedef struct Date Date;
typedef struct TimeOfDay TimeOfDay;
typedef struct DateTime DateTime;
typedef struct OffsetDateTime OffsetDateTime;
typedef uint32_t FileAccess;
#define FileAccess_READ ((FileAccess)0)
#define FileAccess_WRITE ((FileAccess)1)
#define FileAccess_READ_WRITE ((FileAccess)2)
typedef uint32_t FileMode;
#define FileMode_OPEN_EXISTING ((FileMode)0)
#define FileMode_CREATE ((FileMode)1)
#define FileMode_CREATE_OR_TRUNCATE ((FileMode)2)
#define FileMode_APPEND ((FileMode)3)
typedef uint32_t IoError;
#define IoError_OK ((IoError)0)
#define IoError_UNKNOWN ((IoError)1)
#define IoError_INVALID_ARGUMENT ((IoError)2)
#define IoError_NOT_SUPPORTED ((IoError)3)
#define IoError_NOT_FOUND ((IoError)4)
#define IoError_ALREADY_EXISTS ((IoError)5)
#define IoError_PERMISSION_DENIED ((IoError)6)
#define IoError_BUSY ((IoError)7)
#define IoError_INTERRUPTED ((IoError)8)
#define IoError_WOULD_BLOCK ((IoError)9)
#define IoError_TOO_MANY_OPEN_FILES ((IoError)10)
#define IoError_PATH_TOO_LONG ((IoError)11)
#define IoError_NO_SPACE ((IoError)12)
#define IoError_READ_ONLY ((IoError)13)
#define IoError_IS_DIRECTORY ((IoError)14)
#define IoError_NOT_DIRECTORY ((IoError)15)
#define IoError_DIRECTORY_NOT_EMPTY ((IoError)16)
#define IoError_BROKEN_PIPE ((IoError)17)
#define IoError_IO ((IoError)18)
#define IoError_NO_MEMORY ((IoError)19)
#define IoError_TIMEOUT ((IoError)20)
typedef uint32_t Weekday;
#define Weekday_INVALID ((Weekday)0)
#define Weekday_MONDAY ((Weekday)1)
#define Weekday_TUESDAY ((Weekday)2)
#define Weekday_WEDNESDAY ((Weekday)3)
#define Weekday_THURSDAY ((Weekday)4)
#define Weekday_FRIDAY ((Weekday)5)
#define Weekday_SATURDAY ((Weekday)6)
#define Weekday_SUNDAY ((Weekday)7)
typedef intptr_t FileHandle;
typedef uintptr_t (* CharFormatter)(const void *context, char *buffer, uintptr_t buffer_length);
typedef bool (* ByteReader)(void *context, uintptr_t *current, uint8_t *buffer, uintptr_t buffer_length);
typedef bool (* ByteWriter)(void *context, uintptr_t *current, uint8_t *buffer, uintptr_t buffer_length);
typedef bool (* CharReader)(void *context, uintptr_t *current, char *buffer, uintptr_t buffer_length);
typedef bool (* CharWriter)(void *context, uintptr_t *current, char *buffer, uintptr_t buffer_length);
typedef bool (* WCharReader)(void *context, uintptr_t *current, uint16_t *buffer, uintptr_t buffer_length);
typedef bool (* WCharWriter)(void *context, uintptr_t *current, uint16_t *buffer, uintptr_t buffer_length);
typedef bool (* ACharReader)(void *context, uintptr_t *current, char *buffer, uintptr_t buffer_length);
typedef bool (* ACharWriter)(void *context, uintptr_t *current, char *buffer, uintptr_t buffer_length);
typedef int64_t TimeSpan;
typedef int16_t UtcOffset;
typedef int64_t Instant;
typedef intptr_t TimerHandle;
struct Allocator
{
	void *(* alloc)(Allocator **ctx, uintptr_t size);
	void *(* realloc)(Allocator **ctx, void *ptr, uintptr_t newSize);
	void (* free)(Allocator **ctx, void *ptr);
};
struct Assertion
{
	const char *message;
	const char *sourcefile;
	uint32_t sourceline;
};
struct FileOptions
{
	bool sequential;
	bool randomAccess;
	bool writeThrough;
	bool allowSharedRead;
	bool allowSharedWrite;
};
struct HashPolicy
{
	uintptr_t (* hash)(void *key);
	bool (* equals)(void *left, void *right);
};
struct Date
{
	uint16_t year;
	uint8_t month;
	uint8_t day;
};
struct TimeOfDay
{
	uint8_t hour;
	uint8_t minute;
	uint8_t second;
	uint8_t fraction;
};
struct DateTime
{
	Date date;
	TimeOfDay time;
};
struct OffsetDateTime
{
	DateTime local;
	UtcOffset offset;
};
void *malloc(uintptr_t size);
void *realloc(void *ptr, uintptr_t new_size);
void free(void *ptr);
void *HeapAllocator_alloc(HeapAllocator *this, uintptr_t size);
void *HeapAllocator_realloc(HeapAllocator *this, void *ptr, uintptr_t newSize);
void HeapAllocator_free(HeapAllocator *this, void *ptr);
Allocator **HeapAllocator_getAllocator(const HeapAllocator *this);
void HeapAllocator_destroy(HeapAllocator *this);
HeapAllocator *HeapAllocator_create(void);
void Array_clear(void *this, uintptr_t this_length, uintptr_t sizeof_T);
void *Array_copyArray(const void *this, uintptr_t this_length, uintptr_t sizeof_T, Allocator **allocator, uintptr_t *result_length);
void Array_copyTo(const void *this, uintptr_t this_length, void *destination, uintptr_t destination_length, uintptr_t sizeof_T);
void Array_copyFrom(void *this, uintptr_t this_length, const void *source, uintptr_t source_length, uintptr_t sizeof_T);
void Array_resize(void **this, uintptr_t *this_length, uintptr_t newSize, uintptr_t sizeof_T, Allocator **allocator);
void Array_reverse(void *this, uintptr_t this_length, uintptr_t sizeof_T);
void Array_sort(void *this, uintptr_t this_length, int32_t (* compare)(void *arg0, void *arg1, void *arg2), void *compare_context, uintptr_t sizeof_T);
intptr_t Array_binarySearch(const void *this, uintptr_t this_length, void *value, int32_t (* compare)(void *arg0, void *arg1, void *arg2), void *compare_context, uintptr_t sizeof_T);
intptr_t Array_findIndex(const void *this, uintptr_t this_length, void *item, bool (* equals)(void *arg0, void *arg1, void *arg2), void *equals_context, uintptr_t sizeof_T);
intptr_t Array_findLastIndex(const void *this, uintptr_t this_length, void *item, bool (* equals)(void *arg0, void *arg1, void *arg2), void *equals_context, uintptr_t sizeof_T);
void camp_assert(bool condition, const char *message, const char *sourcefile, uint32_t sourceline, Assertion **assertion);
void camp_fail(const char *message, const char *sourcefile, uint32_t sourceline, Assertion **assertion);
intptr_t ACharArray_indexOf(const char *this, uintptr_t this_length, const char *match, uintptr_t match_length, bool caseInsensitive);
intptr_t ACharArray_indexOfChar(const char *this, uintptr_t this_length, char match, bool caseInsensitive);
intptr_t ACharArray_indexOfAnyChar(const char *this, uintptr_t this_length, const char *matches, uintptr_t matches_length, bool caseInsensitive);
intptr_t ACharArray_lastIndexOf(const char *this, uintptr_t this_length, const char *match, uintptr_t match_length, bool caseInsensitive);
intptr_t ACharArray_lastIndexOfChar(const char *this, uintptr_t this_length, char match, bool caseInsensitive);
intptr_t ACharArray_lastIndexOfAnyChar(const char *this, uintptr_t this_length, const char *matches, uintptr_t matches_length, bool caseInsensitive);
bool ACharArray_startsWith(const char *this, uintptr_t this_length, const char *match, uintptr_t match_length, bool caseInsensitive);
bool ACharArray_startsWithChar(const char *this, uintptr_t this_length, char match, bool caseInsensitive);
bool ACharArray_endsWith(const char *this, uintptr_t this_length, const char *match, uintptr_t match_length, bool caseInsensitive);
bool ACharArray_endsWithChar(const char *this, uintptr_t this_length, char match, bool caseInsensitive);
intptr_t ACharArray_compareTo(const char *this, uintptr_t this_length, const char *other, uintptr_t other_length, bool caseInsensitive);
const char *ACharArray_trim(const char *this, uintptr_t this_length, uintptr_t *result_length);
const char *ACharArray_trimStart(const char *this, uintptr_t this_length, uintptr_t *result_length);
const char *ACharArray_trimEnd(const char *this, uintptr_t this_length, uintptr_t *result_length);
const char *ACharArray_stringCopy(const char *this, uintptr_t this_length, Allocator **allocator);
const char *ACharArray_uppercaseCopy(const char *this, uintptr_t this_length, Allocator **allocator);
const char *ACharArray_lowercaseCopy(const char *this, uintptr_t this_length, Allocator **allocator);
const char *AStringArray_concatCopy(const char **this, uintptr_t this_length, Allocator **allocator);
const char *AStringArray_joinCopy(const char **this, uintptr_t this_length, const char *separator, uintptr_t separator_length, Allocator **allocator);
uintptr_t AString_getLength(const char *this);
CharReader Console_getReader(void **result_context);
CharWriter Console_getWriter(void **result_context);
CharWriter Console_getError(void **result_context);
void Console_writeCharFormatter(CharFormatter value, void *value_context);
void Console_writeChar(char value);
void Console_writeCharArray(const char *value, uintptr_t value_length);
void Console_writeString(const char *value);
void Console_writeBool(bool value);
void Console_writeByte(uint8_t value);
void Console_writeSByte(int8_t value);
void Console_writeUShort(uint16_t value);
void Console_writeShort(int16_t value);
void Console_writeUInt(uint32_t value);
void Console_writeInt(int32_t value);
void Console_writeULong(uint64_t value);
void Console_writeLong(int64_t value);
void Console_writeNUInt(uintptr_t value);
void Console_writeNInt(intptr_t value);
void Console_writeLineCharFormatter(CharFormatter value, void *value_context);
void Console_writeLineChar(char value);
void Console_writeLineCharArray(const char *value, uintptr_t value_length);
void Console_writeLineString(const char *value);
void Console_writeLineBool(bool value);
void Console_writeLineByte(uint8_t value);
void Console_writeLineSByte(int8_t value);
void Console_writeLineUShort(uint16_t value);
void Console_writeLineShort(int16_t value);
void Console_writeLineUInt(uint32_t value);
void Console_writeLineInt(int32_t value);
void Console_writeLineULong(uint64_t value);
void Console_writeLineLong(int64_t value);
void Console_writeLineNUInt(uintptr_t value);
void Console_writeLineNInt(intptr_t value);
void Console_newLine(void);
char Console_readChar(void);
const char *Console_readLine(Allocator **allocator);
void Console_destroy(Console *this);
Console *Console_create(void);
void FileHandle_close(FileHandle this);
FileHandle FileHandle_open(const char *path, FileAccess access, FileMode mode, FileOptions options, IoError *error);
uint64_t FileHandle_getLength(const FileHandle this, IoError *error);
uint64_t FileHandle_getPosition(const FileHandle this, IoError *error);
void FileHandle_setPosition(FileHandle this, uint64_t value, IoError *error);
void FileHandle_read(FileHandle this, uint8_t *buffer, uintptr_t buffer_length, uintptr_t *readCount, IoError *error);
void FileHandle_write(FileHandle this, const uint8_t *buffer, uintptr_t buffer_length, IoError *error);
ByteReader FileHandle_getByteReader(const FileHandle this, void **result_context);
CharReader FileHandle_getCharReader(const FileHandle this, void **result_context);
ByteWriter FileHandle_getByteWriter(const FileHandle this, void **result_context);
CharWriter FileHandle_getCharWriter(const FileHandle this, void **result_context);
const char *CharFormatter_copyString(CharFormatter this, void *this_context, Allocator **allocator);
uintptr_t Bool_format(bool *this, char *buffer, uintptr_t buffer_length);
uintptr_t Byte_format(uint8_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t SByte_format(int8_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t UShort_format(uint16_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t Short_format(int16_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t UInt_format(uint32_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t Int_format(int32_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t NUInt_format(uintptr_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t NInt_format(intptr_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t ULong_format(uint64_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t Long_format(int64_t *this, char *buffer, uintptr_t buffer_length);
uintptr_t SByte_hashcode(int8_t *this);
bool SByte_hashEquals(int8_t *this, int8_t *other);
uintptr_t UShort_hashcode(uint16_t *this);
bool UShort_hashEquals(uint16_t *this, uint16_t *other);
uintptr_t Short_hashcode(int16_t *this);
bool Short_hashEquals(int16_t *this, int16_t *other);
uintptr_t UInt_hashcode(uint32_t *this);
bool UInt_hashEquals(uint32_t *this, uint32_t *other);
uintptr_t Int_hashcode(int32_t *this);
bool Int_hashEquals(int32_t *this, int32_t *other);
uintptr_t ULong_hashcode(uint64_t *this);
bool ULong_hashEquals(uint64_t *this, uint64_t *other);
uintptr_t Long_hashcode(int64_t *this);
bool Long_hashEquals(int64_t *this, int64_t *other);
uintptr_t NUInt_hashcode(uintptr_t *this);
bool NUInt_hashEquals(uintptr_t *this, uintptr_t *other);
uintptr_t NInt_hashcode(intptr_t *this);
bool NInt_hashEquals(intptr_t *this, intptr_t *other);
uintptr_t hashcodePointer(void **this);
bool hashEqualsPointer(void **this, void **other);
HashPolicy Ptr_hashPolicy(void);
uintptr_t String_hashcode(const char **this);
uintptr_t String_hashcodeCaseInsensitive(const char **this);
bool String_hashEquals(const char **this, const char **other);
bool String_hashEqualsCaseInsensitive(const char **this, const char **other);
void HashMap_setItem(HashMap *this, void *key, void *value);
bool HashMap_tryGet(const HashMap *this, void *key, void *value);
void HashMap_getItem(const HashMap *this, void *key, void *__result);
bool HashMap_containsKey(const HashMap *this, void *key);
bool HashMap_remove(HashMap *this, void *key);
void HashMap_clear(HashMap *this, bool deleteBuffer);
uintptr_t HashMap_getLength(const HashMap *this);
uintptr_t HashMap_getCapacity(const HashMap *this);
HashMap *HashMap_create(HashPolicy policy, uintptr_t sizeof_K, uintptr_t sizeof_V, Allocator **allocator);
void HashMap_destroy(HashMap *this);
bool HashSet_add(HashSet *this, void *key);
bool HashSet_contains(HashSet *this, void *key);
bool HashSet_remove(HashSet *this, void *key);
void HashSet_clear(HashSet *this, bool deleteBuffer);
uintptr_t HashSet_getLength(const HashSet *this);
uintptr_t HashSet_getCapacity(const HashSet *this);
void *HashSet_copyArray(HashSet *this, uintptr_t *result_length);
HashSet *HashSet_create(HashPolicy policy, uintptr_t sizeof_K, Allocator **allocator);
void HashSet_destroy(HashSet *this);
void *List_getAddressOf(const List *this, uintptr_t at);
void List_add(List *this, void *item, uintptr_t at);
void List_setItem(List *this, uintptr_t at, void *value);
void List_getItem(const List *this, uintptr_t at, void *__result);
uintptr_t List_remove(List *this, uintptr_t at);
uintptr_t List_removeRange(List *this, uintptr_t startAt, uintptr_t count);
void List_clear(List *this, bool deleteBuffer);
List *List_copyList(List *this, uintptr_t startAt, uintptr_t count);
void List_addRange(List *this, const void *array, uintptr_t array_length, uintptr_t at);
void *List_takeBuffer(List *this, uintptr_t *result_length);
void *List_copyArray(List *this, uintptr_t startAt, uintptr_t count, uintptr_t *result_length);
void List_copyTo(List *this, void *dest, uintptr_t dest_length, uintptr_t destIndex, uintptr_t startAt, uintptr_t count);
intptr_t List_findIndex(List *this, void *item, bool (* equals)(void *arg0, void *arg1, void *arg2), void *equals_context, uintptr_t startAt, uintptr_t count);
intptr_t List_findLastIndex(List *this, void *item, bool (* equals)(void *arg0, void *arg1, void *arg2), void *equals_context, uintptr_t startAt, uintptr_t count);
intptr_t List_binarySearch(List *this, void *item, int32_t (* comparer)(void *arg0, void *arg1, void *arg2), void *comparer_context, uintptr_t startAt, uintptr_t count);
void List_sort(List *this, int32_t (* comparer)(void *arg0, void *arg1, void *arg2), void *comparer_context);
uintptr_t List_getLength(const List *this);
uintptr_t List_getCapacity(const List *this);
void List_ensureCapacity(List *this, uintptr_t minimumCapacity);
List *List_create(uintptr_t sizeof_T, Allocator **allocator);
void List_destroy(List *this);
CharWriter List_getCharWriter(List *this, void **result_context);
uint8_t absSByte(int8_t value);
uint16_t absShort(int16_t value);
uint32_t absInt(int32_t value);
uint64_t absLong(int64_t value);
uint8_t minByte(uint8_t left, uint8_t right);
uint8_t maxByte(uint8_t left, uint8_t right);
int8_t minSByte(int8_t left, int8_t right);
int8_t maxSByte(int8_t left, int8_t right);
int16_t minShort(int16_t left, int16_t right);
int16_t maxShort(int16_t left, int16_t right);
uint16_t minUShort(uint16_t left, uint16_t right);
uint16_t maxUShort(uint16_t left, uint16_t right);
int32_t minInt(int32_t left, int32_t right);
int32_t maxInt(int32_t left, int32_t right);
uint32_t minUInt(uint32_t left, uint32_t right);
uint32_t maxUInt(uint32_t left, uint32_t right);
int64_t minLong(int64_t left, int64_t right);
int64_t maxLong(int64_t left, int64_t right);
uint64_t minULong(uint64_t left, uint64_t right);
uint64_t maxULong(uint64_t left, uint64_t right);
intptr_t minNInt(intptr_t left, intptr_t right);
intptr_t maxNInt(intptr_t left, intptr_t right);
uintptr_t minNUInt(uintptr_t left, uintptr_t right);
uintptr_t maxNUInt(uintptr_t left, uintptr_t right);
uint32_t minUChar(uint32_t left, uint32_t right);
uint32_t maxUChar(uint32_t left, uint32_t right);
float minFloat(float left, float right);
float maxFloat(float left, float right);
double minDouble(double left, double right);
double maxDouble(double left, double right);
bool CharArray_tryParseInt(const char *this, uintptr_t this_length, int32_t *result);
bool CharArray_tryParseUInt(const char *this, uintptr_t this_length, uint32_t *result);
bool CharArray_tryParseLong(const char *this, uintptr_t this_length, int64_t *result);
bool CharArray_tryParseULong(const char *this, uintptr_t this_length, uint64_t *result);
bool CharArray_tryParseDouble(const char *this, uintptr_t this_length, double *result);
const char *CharArray_copyString(const char *this, uintptr_t this_length, Allocator **allocator);
const uint16_t *CharArray_copyWString(const char *this, uintptr_t this_length, Allocator **allocator);
const char *CharArray_copyAString(const char *this, uintptr_t this_length, char unrepresentable, Allocator **allocator);
const char *WCharArray_copyString(const uint16_t *this, uintptr_t this_length, Allocator **allocator);
const uint16_t *WCharArray_copyWString(const uint16_t *this, uintptr_t this_length, Allocator **allocator);
const char *WCharArray_copyAString(const uint16_t *this, uintptr_t this_length, char unrepresentable, Allocator **allocator);
const char *ACharArray_copyString(const char *this, uintptr_t this_length, Allocator **allocator);
const uint16_t *ACharArray_copyWString(const char *this, uintptr_t this_length, Allocator **allocator);
const char *ACharArray_copyAString(const char *this, uintptr_t this_length, char unrepresentable, Allocator **allocator);
CharReader ByteReader_getCharReader(ByteReader this, void *this_context, void **result_context);
WCharReader ByteReader_getWCharReader(ByteReader this, void *this_context, void **result_context);
ACharReader ByteReader_getACharReader(ByteReader this, void *this_context, void **result_context);
CharWriter ByteWriter_getCharWriter(ByteWriter this, void *this_context, void **result_context);
WCharWriter ByteWriter_getWCharWriter(ByteWriter this, void *this_context, void **result_context);
ACharWriter ByteWriter_getACharWriter(ByteWriter this, void *this_context, void **result_context);
bool ByteWriter_tryWriteAll(ByteWriter this, void *this_context, const uint8_t *value, uintptr_t value_length, IoError *error);
void CharWriter_writeChar(CharWriter this, void *this_context, char value);
bool CharWriter_tryWriteChar(CharWriter this, void *this_context, char value, IoError *error);
void CharWriter_writeCharArray(CharWriter this, void *this_context, const char *value, uintptr_t value_length);
bool CharWriter_tryWriteCharArray(CharWriter this, void *this_context, const char *value, uintptr_t value_length, IoError *error);
void CharWriter_newLine(CharWriter this, void *this_context);
bool CharWriter_tryNewLine(CharWriter this, void *this_context, IoError *error);
void CharWriter_writeCharFormatter(CharWriter this, void *this_context, CharFormatter formatter, void *formatter_context);
bool CharWriter_tryWriteCharFormatter(CharWriter this, void *this_context, CharFormatter formatter, void *formatter_context, IoError *error);
void CharWriter_writeLineCharFormatter(CharWriter this, void *this_context, CharFormatter formatter, void *formatter_context);
bool CharWriter_tryWriteLineCharFormatter(CharWriter this, void *this_context, CharFormatter formatter, void *formatter_context, IoError *error);
void CharWriter_writeLineCharArray(CharWriter this, void *this_context, const char *value, uintptr_t value_length);
bool CharWriter_tryWriteLineCharArray(CharWriter this, void *this_context, const char *value, uintptr_t value_length, IoError *error);
void CharWriter_writeBool(CharWriter this, void *this_context, bool value);
bool CharWriter_tryWriteBool(CharWriter this, void *this_context, bool value, IoError *error);
void CharWriter_writeSByte(CharWriter this, void *this_context, int8_t value);
void CharWriter_writeByte(CharWriter this, void *this_context, uint8_t value);
void CharWriter_writeShort(CharWriter this, void *this_context, int16_t value);
void CharWriter_writeUShort(CharWriter this, void *this_context, uint16_t value);
void CharWriter_writeInt(CharWriter this, void *this_context, int32_t value);
void CharWriter_writeUInt(CharWriter this, void *this_context, uint32_t value);
void CharWriter_writeLong(CharWriter this, void *this_context, int64_t value);
void CharWriter_writeULong(CharWriter this, void *this_context, uint64_t value);
void CharWriter_writeNInt(CharWriter this, void *this_context, intptr_t value);
void CharWriter_writeNUInt(CharWriter this, void *this_context, uintptr_t value);
void CharWriter_writeLineSByte(CharWriter this, void *this_context, int8_t value);
void CharWriter_writeLineByte(CharWriter this, void *this_context, uint8_t value);
void CharWriter_writeLineShort(CharWriter this, void *this_context, int16_t value);
void CharWriter_writeLineUShort(CharWriter this, void *this_context, uint16_t value);
void CharWriter_writeLineInt(CharWriter this, void *this_context, int32_t value);
void CharWriter_writeLineUInt(CharWriter this, void *this_context, uint32_t value);
void CharWriter_writeLineLong(CharWriter this, void *this_context, int64_t value);
void CharWriter_writeLineULong(CharWriter this, void *this_context, uint64_t value);
void CharWriter_writeLineNInt(CharWriter this, void *this_context, intptr_t value);
void CharWriter_writeLineNUInt(CharWriter this, void *this_context, uintptr_t value);
void CharWriter_tryWriteSByte(CharWriter this, void *this_context, int8_t value, IoError *error);
void CharWriter_tryWriteByte(CharWriter this, void *this_context, uint8_t value, IoError *error);
void CharWriter_tryWriteShort(CharWriter this, void *this_context, int16_t value, IoError *error);
void CharWriter_tryWriteUShort(CharWriter this, void *this_context, uint16_t value, IoError *error);
void CharWriter_tryWriteInt(CharWriter this, void *this_context, int32_t value, IoError *error);
void CharWriter_tryWriteUInt(CharWriter this, void *this_context, uint32_t value, IoError *error);
void CharWriter_tryWriteLong(CharWriter this, void *this_context, int64_t value, IoError *error);
void CharWriter_tryWriteULong(CharWriter this, void *this_context, uint64_t value, IoError *error);
void CharWriter_tryWriteNInt(CharWriter this, void *this_context, intptr_t value, IoError *error);
void CharWriter_tryWriteNUInt(CharWriter this, void *this_context, uintptr_t value, IoError *error);
void CharWriter_tryWriteLineSByte(CharWriter this, void *this_context, int8_t value, IoError *error);
void CharWriter_tryWriteLineByte(CharWriter this, void *this_context, uint8_t value, IoError *error);
void CharWriter_tryWriteLineShort(CharWriter this, void *this_context, int16_t value, IoError *error);
void CharWriter_tryWriteLineUShort(CharWriter this, void *this_context, uint16_t value, IoError *error);
void CharWriter_tryWriteLineInt(CharWriter this, void *this_context, int32_t value, IoError *error);
void CharWriter_tryWriteLineUInt(CharWriter this, void *this_context, uint32_t value, IoError *error);
void CharWriter_tryWriteLineLong(CharWriter this, void *this_context, int64_t value, IoError *error);
void CharWriter_tryWriteLineULong(CharWriter this, void *this_context, uint64_t value, IoError *error);
void CharWriter_tryWriteLineNInt(CharWriter this, void *this_context, intptr_t value, IoError *error);
void CharWriter_tryWriteLineNUInt(CharWriter this, void *this_context, uintptr_t value, IoError *error);
void CharWriter_writeFloat(CharWriter this, void *this_context, float value);
bool CharWriter_tryWriteFloat(CharWriter this, void *this_context, float value, IoError *error);
void CharWriter_writeDouble(CharWriter this, void *this_context, double value);
bool CharWriter_tryWriteDouble(CharWriter this, void *this_context, double value, IoError *error);
char CharReader_readChar(CharReader this, void *this_context, IoError *error);
const char *CharReader_readLine(CharReader this, void *this_context, Allocator **allocator, IoError *error);
const char *CharReader_readToEnd(CharReader this, void *this_context, Allocator **allocator, IoError *error);
intptr_t CharArray_indexOf(const char *this, uintptr_t this_length, const char *match, uintptr_t match_length, bool caseInsensitive);
intptr_t CharArray_indexOfChar(const char *this, uintptr_t this_length, uint32_t match, bool caseInsensitive);
intptr_t CharArray_indexOfAnyChar(const char *this, uintptr_t this_length, const uint32_t *matches, uintptr_t matches_length, bool caseInsensitive);
intptr_t CharArray_lastIndexOf(const char *this, uintptr_t this_length, const char *match, uintptr_t match_length, bool caseInsensitive);
intptr_t CharArray_lastIndexOfChar(const char *this, uintptr_t this_length, uint32_t match, bool caseInsensitive);
intptr_t CharArray_lastIndexOfAnyChar(const char *this, uintptr_t this_length, const uint32_t *matches, uintptr_t matches_length, bool caseInsensitive);
bool CharArray_startsWith(const char *this, uintptr_t this_length, const char *match, uintptr_t match_length, bool caseInsensitive);
bool CharArray_startsWithChar(const char *this, uintptr_t this_length, uint32_t match, bool caseInsensitive);
bool CharArray_endsWith(const char *this, uintptr_t this_length, const char *match, uintptr_t match_length, bool caseInsensitive);
bool CharArray_endsWithChar(const char *this, uintptr_t this_length, uint32_t match, bool caseInsensitive);
intptr_t CharArray_compareTo(const char *this, uintptr_t this_length, const char *other, uintptr_t other_length, bool caseInsensitive);
uintptr_t CharArray_countChars(const char *this, uintptr_t this_length);
uint32_t CharArray_getChar(const char *this, uintptr_t this_length, uintptr_t unit);
uintptr_t CharArray_getCharUnits(const char *this, uintptr_t this_length, uintptr_t unit);
const char *CharArray_trim(const char *this, uintptr_t this_length, uintptr_t *result_length);
const char *CharArray_trimStart(const char *this, uintptr_t this_length, uintptr_t *result_length);
const char *CharArray_trimEnd(const char *this, uintptr_t this_length, uintptr_t *result_length);
const char *CharArray_stringCopy(const char *this, uintptr_t this_length, Allocator **allocator);
const char *CharArray_uppercaseCopy(const char *this, uintptr_t this_length, Allocator **allocator);
const char *CharArray_lowercaseCopy(const char *this, uintptr_t this_length, Allocator **allocator);
const char *StringArray_concatCopy(const char **this, uintptr_t this_length, Allocator **allocator);
const char *StringArray_joinCopy(const char **this, uintptr_t this_length, const char *separator, uintptr_t separator_length, Allocator **allocator);
uintptr_t String_getLength(const char *this);
TimeSpan TimeSpan_fromMs(int64_t value);
TimeSpan TimeSpan_fromSeconds(int64_t value);
TimeSpan TimeSpan_fromMinutes(int64_t value);
TimeSpan TimeSpan_fromHours(int64_t value);
TimeSpan TimeSpan_fromDays(int64_t value);
bool TimeSpan_isValid(const TimeSpan this);
int64_t TimeSpan_getMs(const TimeSpan this);
int64_t TimeSpan_getSeconds(const TimeSpan this);
int64_t TimeSpan_getMinutes(const TimeSpan this);
int64_t TimeSpan_getHours(const TimeSpan this);
int64_t TimeSpan_getDays(const TimeSpan this);
double TimeSpan_getTotalSeconds(const TimeSpan this);
double TimeSpan_getTotalMinutes(const TimeSpan this);
double TimeSpan_getTotalHours(const TimeSpan this);
double TimeSpan_getTotalDays(const TimeSpan this);
TimeSpan TimeSpan_add(const TimeSpan this, TimeSpan other);
TimeSpan TimeSpan_subtract(const TimeSpan this, TimeSpan other);
TimeSpan TimeSpan_negate(const TimeSpan this);
TimeSpan TimeSpan_abs(const TimeSpan this);
uintptr_t TimeSpan_format(TimeSpan *this, char *buffer, uintptr_t buffer_length);
UtcOffset UtcOffset_fromHours(int16_t hours, uint16_t minutes);
bool UtcOffset_isValid(const UtcOffset this);
int16_t UtcOffset_getHours(const UtcOffset this);
uint8_t UtcOffset_getMinutes(const UtcOffset this);
int16_t UtcOffset_getTotalMinutes(const UtcOffset this);
uintptr_t UtcOffset_format(UtcOffset *this, char *buffer, uintptr_t buffer_length);
Instant Instant_utcNow(void);
Instant Instant_fromUnixSeconds(int64_t seconds);
Instant Instant_fromUnixMs(int64_t ms);
bool Instant_isValid(const Instant this);
int64_t Instant_getUnixSeconds(const Instant this);
int64_t Instant_getUnixMs(const Instant this);
Instant Instant_add(const Instant this, TimeSpan span);
Instant Instant_subtract(const Instant this, TimeSpan span);
TimeSpan Instant_since(const Instant this, Instant earlier);
DateTime Instant_getUtcDateTime(const Instant this);
OffsetDateTime Instant_getOffsetDateTime(const Instant this, UtcOffset offset);
uintptr_t Instant_format(Instant *this, char *buffer, uintptr_t buffer_length);
Date Date_today(void);
bool Date_isValid(const Date *this);
bool Date_getLeapYear(const Date *this);
uint8_t Date_getDaysInMonth(const Date *this);
Weekday Date_getWeekday(const Date *this);
Date Date_addDays(const Date *this, int32_t days);
int32_t Date_daysUntil(const Date *this, Date end);
uintptr_t Date_format(const Date *this, char *buffer, uintptr_t buffer_length);
bool TimeOfDay_isValid(const TimeOfDay *this);
uint16_t TimeOfDay_getMs(const TimeOfDay *this);
TimeSpan TimeOfDay_getSinceMidnight(const TimeOfDay *this);
uintptr_t TimeOfDay_format(const TimeOfDay *this, char *buffer, uintptr_t buffer_length);
DateTime DateTime_now(void);
bool DateTime_isValid(const DateTime *this);
Instant DateTime_toInstant(const DateTime *this, UtcOffset offset);
uintptr_t DateTime_format(const DateTime *this, char *buffer, uintptr_t buffer_length);
void DateTime_op_initnew(DateTime *this, uint16_t year, uint8_t month, uint8_t day, uint8_t hour, uint8_t minute, uint8_t second, uint8_t fraction);
DateTime *DateTime_create(uint16_t year, uint8_t month, uint8_t day, uint8_t hour, uint8_t minute, uint8_t second, uint8_t fraction);
OffsetDateTime OffsetDateTime_localNow(void);
OffsetDateTime OffsetDateTime_utcNow(void);
bool OffsetDateTime_isValid(const OffsetDateTime *this);
Instant OffsetDateTime_toInstant(const OffsetDateTime *this);
uintptr_t OffsetDateTime_format(const OffsetDateTime *this, char *buffer, uintptr_t buffer_length);
void OffsetDateTime_op_initnew(OffsetDateTime *this, UtcOffset offset, uint16_t year, uint8_t month, uint8_t day, uint8_t hour, uint8_t minute, uint8_t second, uint8_t fraction);
OffsetDateTime *OffsetDateTime_create(UtcOffset offset, uint16_t year, uint8_t month, uint8_t day, uint8_t hour, uint8_t minute, uint8_t second, uint8_t fraction);
bool CharArray_tryParseDate(const char *this, uintptr_t this_length, Date *value);
bool CharArray_tryParseTimeOfDay(const char *this, uintptr_t this_length, TimeOfDay *value);
bool CharArray_tryParseDateTime(const char *this, uintptr_t this_length, DateTime *value);
bool CharArray_tryParseOffsetDateTime(const char *this, uintptr_t this_length, OffsetDateTime *value);
bool CharArray_tryParseInstant(const char *this, uintptr_t this_length, Instant *value);
bool CharArray_tryParseTimeSpan(const char *this, uintptr_t this_length, TimeSpan *value);
bool CharArray_tryParseUtcOffset(const char *this, uintptr_t this_length, UtcOffset *value);
void sleep(uintptr_t timeoutMs);
void sleepAsync(uintptr_t timeoutMs, void (* complete)(void *arg0), void *complete_context);
TimerHandle startTimer(uintptr_t intervalMs, void (* callback)(void *arg0, TimerHandle arg1), void *callback_context);
void stopTimer(TimerHandle handle);
intptr_t atomicExchangeNInt(intptr_t *dest, intptr_t value);
uintptr_t atomicExchangeNUInt(uintptr_t *dest, uintptr_t value);
void *atomicExchangePtr(void **dest, void *value);
intptr_t atomicCompareExchangeNInt(intptr_t *dest, intptr_t expected, intptr_t value);
uintptr_t atomicCompareExchangeNUInt(uintptr_t *dest, uintptr_t expected, uintptr_t value);
void *atomicCompareExchangePtr(void **dest, void *expected, void *value);
intptr_t WCharArray_indexOf(const uint16_t *this, uintptr_t this_length, const uint16_t *match, uintptr_t match_length, bool caseInsensitive);
intptr_t WCharArray_indexOfChar(const uint16_t *this, uintptr_t this_length, uint32_t match, bool caseInsensitive);
intptr_t WCharArray_indexOfAnyChar(const uint16_t *this, uintptr_t this_length, const uint32_t *matches, uintptr_t matches_length, bool caseInsensitive);
intptr_t WCharArray_lastIndexOf(const uint16_t *this, uintptr_t this_length, const uint16_t *match, uintptr_t match_length, bool caseInsensitive);
intptr_t WCharArray_lastIndexOfChar(const uint16_t *this, uintptr_t this_length, uint32_t match, bool caseInsensitive);
intptr_t WCharArray_lastIndexOfAnyChar(const uint16_t *this, uintptr_t this_length, const uint32_t *matches, uintptr_t matches_length, bool caseInsensitive);
bool WCharArray_startsWith(const uint16_t *this, uintptr_t this_length, const uint16_t *match, uintptr_t match_length, bool caseInsensitive);
bool WCharArray_startsWithChar(const uint16_t *this, uintptr_t this_length, uint32_t match, bool caseInsensitive);
bool WCharArray_endsWith(const uint16_t *this, uintptr_t this_length, const uint16_t *match, uintptr_t match_length, bool caseInsensitive);
bool WCharArray_endsWithChar(const uint16_t *this, uintptr_t this_length, uint32_t match, bool caseInsensitive);
intptr_t WCharArray_compareTo(const uint16_t *this, uintptr_t this_length, const uint16_t *other, uintptr_t other_length, bool caseInsensitive);
uintptr_t WCharArray_countChars(const uint16_t *this, uintptr_t this_length);
uint32_t WCharArray_getChar(const uint16_t *this, uintptr_t this_length, uintptr_t unit);
uintptr_t WCharArray_getCharUnits(const uint16_t *this, uintptr_t this_length, uintptr_t unit);
const uint16_t *WCharArray_trim(const uint16_t *this, uintptr_t this_length, uintptr_t *result_length);
const uint16_t *WCharArray_trimStart(const uint16_t *this, uintptr_t this_length, uintptr_t *result_length);
const uint16_t *WCharArray_trimEnd(const uint16_t *this, uintptr_t this_length, uintptr_t *result_length);
const uint16_t *WCharArray_stringCopy(const uint16_t *this, uintptr_t this_length, Allocator **allocator);
const uint16_t *WCharArray_uppercaseCopy(const uint16_t *this, uintptr_t this_length, Allocator **allocator);
const uint16_t *WCharArray_lowercaseCopy(const uint16_t *this, uintptr_t this_length, Allocator **allocator);
const uint16_t *WStringArray_concatCopy(const uint16_t **this, uintptr_t this_length, Allocator **allocator);
const uint16_t *WStringArray_joinCopy(const uint16_t **this, uintptr_t this_length, const uint16_t *separator, uintptr_t separator_length, Allocator **allocator);
uintptr_t WString_getLength(const uint16_t *this);
#define Byte_MIN ((uint8_t)0)
#define Byte_MAX ((uint8_t)255)
#define SByte_MIN ((int8_t)-128)
#define SByte_MAX ((int8_t)127)
#define Short_MIN ((int16_t)-32768)
#define Short_MAX ((int16_t)32767)
#define UShort_MIN ((uint16_t)0)
#define UShort_MAX ((uint16_t)65535)
#define Int_MIN ((int32_t)-2147483648)
#define Int_MAX ((int32_t)2147483647)
#define UInt_MIN ((uint32_t)0)
#define UInt_MAX ((uint32_t)4294967295)
#define Long_MIN ((int64_t)-9223372036854775808)
#define Long_MAX ((int64_t)9223372036854775807)
#define ULong_MIN ((uint64_t)0)
#define ULong_MAX ((uint64_t)18446744073709551615)
#define NInt_MIN ((intptr_t)-2147483648)
#define NInt_MAX ((intptr_t)2147483647)
#define NUInt_MIN ((uintptr_t)0)
#define NUInt_MAX ((uintptr_t)4294967295)
extern const HashPolicy SByte_HASH_POLICY;
extern const HashPolicy UShort_HASH_POLICY;
extern const HashPolicy Short_HASH_POLICY;
extern const HashPolicy UInt_HASH_POLICY;
extern const HashPolicy Int_HASH_POLICY;
extern const HashPolicy ULong_HASH_POLICY;
extern const HashPolicy Long_HASH_POLICY;
extern const HashPolicy NUInt_HASH_POLICY;
extern const HashPolicy NInt_HASH_POLICY;
extern const HashPolicy String_HASH_POLICY;
extern const HashPolicy String_CASE_INSENSITIVE_HASH_POLICY;
extern const Allocator *HeapAllocator_Allocator;
extern const TimeSpan TimeSpan_INVALID;
extern const TimeSpan TimeSpan_ZERO;
extern const TimeSpan TimeSpan_MIN;
extern const TimeSpan TimeSpan_MAX;
extern const UtcOffset UtcOffset_INVALID;
extern const UtcOffset UtcOffset_UTC;
extern const Instant Instant_INVALID;
extern const Instant Instant_UNIX_EPOCH;
extern const Date Date_INVALID;
extern const TimeOfDay TimeOfDay_INVALID;
extern const TimeOfDay TimeOfDay_MIDNIGHT;
extern const DateTime DateTime_INVALID;
extern const OffsetDateTime OffsetDateTime_INVALID;

#endif
