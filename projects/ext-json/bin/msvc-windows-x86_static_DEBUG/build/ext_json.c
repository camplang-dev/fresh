#include "ext_json_private.h"

/* Private file declarations. */
static void JsonWriter_writePropertySeparator(JsonWriter *this);
static void JsonWriter_beforeValue(JsonWriter *this);
static void JsonWriter_afterValue(JsonWriter *this);
static void JsonWriter_writeRaw(JsonWriter *this, const char *value, uintptr_t value_length);
static void JsonWriter_push(JsonWriter *this, JsonWriterContainer container);
static bool JsonWriter_isCompact(JsonWriter *this);
static void JsonWriter_writeNewLine(JsonWriter *this);
static void JsonWriter_writeIndent(JsonWriter *this, uintptr_t level);
static JsonScanResult scanView(const char *range, uintptr_t range_length);
static JsonScanResult scanValueStart(const char *range, uintptr_t range_length);
static JsonScanResult scanStringView(const char *range, uintptr_t range_length);
static JsonScanResult scanNumberView(const char *range, uintptr_t range_length);
static JsonScanResult scanContainer(const char *range, uintptr_t range_length, char open, char close, JsonType type);
static JsonPropertyScanResult scanProperty(const char *range, uintptr_t range_length);
static intptr_t findStringEnd(const char *range, uintptr_t range_length, uintptr_t start);
static uintptr_t skipWhitespace(const char *range, uintptr_t range_length, uintptr_t start);
static bool isJsonWhitespace(char ch);
static bool rangeStartsWith(const char *range, uintptr_t range_length, const char *prefix, uintptr_t prefix_length);
static bool isNumberStart(char ch);
static bool isNumberChar(char ch);
static void writeJsonEscapedString(CharWriter writer, void *writer_context, const char *value, uintptr_t value_length);
static void writeJsonPreEscapedString(CharWriter writer, void *writer_context, const char *value, uintptr_t value_length);
static uintptr_t unescapedFormatCore(const char *value, uintptr_t value_length, char *buffer, uintptr_t buffer_length);
static uintptr_t unescapedLength(const char *value, uintptr_t value_length);
static char unescapeChar(char ch);

const char *JsonView_span(JsonView *this, uintptr_t *result_length)
{
	JsonScanResult result = scanView(this->range, this->range_length);
	if (((result.type == JsonType_ERROR) || (result.type == JsonType_NONE)))
	{
		(*result_length) = 0;
		return 0;
	}
	{
		(*result_length) = result.span_length;
		return result.span;
	}
}

JsonType JsonView_getType(const JsonView *this)
{
	return scanView(this->range, this->range_length).type;
}

bool JsonView_isNull(JsonView *this)
{
	return (JsonView_getType((const JsonView *)(this)) == JsonType_NULL);
}

bool JsonView_isTrue(JsonView *this)
{
	const char *value;
	uintptr_t value_length;
	value = JsonView_span(this, &value_length);
	return ((value_length == 4) && (CharArray_compareTo(value, value_length, "true", 4, false) == 0));
}

bool JsonView_isFalse(JsonView *this)
{
	const char *value;
	uintptr_t value_length;
	value = JsonView_span(this, &value_length);
	return ((value_length == 5) && (CharArray_compareTo(value, value_length, "false", 5, false) == 0));
}

double JsonView_asDouble(JsonView *this)
{
	double value = 0.0;
	if ((JsonView_getType((const JsonView *)(this)) != JsonType_NUMBER))
	{
		return 0.0;
	}
	const char *_elements1;
	uintptr_t _length2;
	_elements1 = JsonView_span(this, &_length2);
	CharArray_tryParseDouble(_elements1, _length2, &value);
	return value;
}

bool JsonView_asBool(JsonView *this)
{
	return JsonView_isTrue(this);
}

int32_t JsonView_asInt(JsonView *this)
{
	int32_t value = 0;
	if ((JsonView_getType((const JsonView *)(this)) != JsonType_NUMBER))
	{
		return 0;
	}
	const char *_elements3;
	uintptr_t _length4;
	_elements3 = JsonView_span(this, &_length4);
	CharArray_tryParseInt(_elements3, _length4, &value);
	return value;
}

const char *JsonView_asStringEscaped(JsonView *this, uintptr_t *result_length)
{
	const char *value;
	uintptr_t value_length;
	value = JsonView_span(this, &value_length);
	if ((((value_length < 2) || (value[0] != '"')) || (value[(value_length - 1)] != '"')))
	{
		(*result_length) = 0;
		return 0;
	}
	{
		(*result_length) = (value_length - 2);
		return &value[1];
	}
}

elementsIter JsonView_elements(JsonView this)
{
	return (elementsIter){ .__state = 0, .__iter_this = this };
}

propertiesIter JsonView_properties(JsonView this)
{
	return (propertiesIter){ .__state = 0, .__iter_this = this };
}

const char *JsonProperty_span(JsonProperty *this, uintptr_t *result_length)
{
	{
		(*result_length) = scanProperty(this->range, this->range_length).span_length;
		return scanProperty(this->range, this->range_length).span;
	}
}

const char *JsonProperty_getNameEscaped(const JsonProperty *this, uintptr_t *result_length)
{
	JsonPropertyScanResult result = scanProperty(this->range, this->range_length);
	if ((!result.valid || (result.name_length < 2)))
	{
		(*result_length) = 0;
		return 0;
	}
	{
		(*result_length) = (result.name_length - 2);
		return &result.name[1];
	}
}

JsonView JsonProperty_getValue(const JsonProperty *this)
{
	JsonPropertyScanResult result = scanProperty(this->range, this->range_length);
	if (!result.valid)
	{
		return (JsonView){ .range = this->range, .range_length = this->range_length };
	}
	return (JsonView){ .range = result.value, .range_length = result.value_length };
}

void JsonWriter_writeNull(JsonWriter *this)
{
	JsonWriter_beforeValue(this);
	CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, "null", 4);
	JsonWriter_afterValue(this);
}

void JsonWriter_writeInt(JsonWriter *this, int32_t value)
{
	JsonWriter_beforeValue(this);
	CharWriter_writeInt((CharWriter)this->writeTo, this->writeTo_context, value);
	JsonWriter_afterValue(this);
}

void JsonWriter_writeBool(JsonWriter *this, bool value)
{
	JsonWriter_beforeValue(this);
	CharWriter_writeBool((CharWriter)this->writeTo, this->writeTo_context, value);
	JsonWriter_afterValue(this);
}

void JsonWriter_writeDouble(JsonWriter *this, double value)
{
	JsonWriter_beforeValue(this);
	CharWriter_writeDouble((CharWriter)this->writeTo, this->writeTo_context, value);
	JsonWriter_afterValue(this);
}

void JsonWriter_writeCharArray(JsonWriter *this, const char *value, uintptr_t value_length)
{
	JsonWriter_beforeValue(this);
	writeJsonEscapedString((CharWriter)this->writeTo, this->writeTo_context, value, value_length);
	JsonWriter_afterValue(this);
}

void JsonWriter_writeString(JsonWriter *this, const char *value)
{
	JsonWriter_writeEscaped(this, value, String_getLength(value));
}

void JsonWriter_writeEscaped(JsonWriter *this, const char *value, uintptr_t value_length)
{
	JsonWriter_beforeValue(this);
	writeJsonPreEscapedString((CharWriter)this->writeTo, this->writeTo_context, value, value_length);
	JsonWriter_afterValue(this);
}

void JsonWriter_writeArrayStart(JsonWriter *this)
{
	JsonWriter_beforeValue(this);
	CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '[');
	JsonWriter_push(this, JsonWriterContainer_ARRAY);
}

void JsonWriter_writeArrayEnd(JsonWriter *this)
{
	if ((this->depth == 0))
	{
		return;
	}
	this->depth--;
	if ((!JsonWriter_isCompact(this) && (((JsonWriterFrame *)(this->stack))[this->depth].count > 0)))
	{
		JsonWriter_writeNewLine(this);
		JsonWriter_writeIndent(this, this->depth);
	}
	CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ']');
	JsonWriter_afterValue(this);
}

void JsonWriter_writeObjectStart(JsonWriter *this)
{
	JsonWriter_beforeValue(this);
	CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '{');
	JsonWriter_push(this, JsonWriterContainer_OBJECT);
}

void JsonWriter_writeObjectEnd(JsonWriter *this)
{
	if ((this->depth == 0))
	{
		return;
	}
	this->depth--;
	if ((!JsonWriter_isCompact(this) && (((JsonWriterFrame *)(this->stack))[this->depth].count > 0)))
	{
		JsonWriter_writeNewLine(this);
		JsonWriter_writeIndent(this, this->depth);
	}
	CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '}');
	JsonWriter_afterValue(this);
}

void JsonWriter_writeName(JsonWriter *this, const char *name, uintptr_t name_length)
{
	if ((this->depth == 0))
	{
		return;
	}
	uintptr_t frame = (this->depth - 1);
	if ((((JsonWriterFrame *)(this->stack))[frame].count > 0))
	{
		CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ',');
	}
	if (!JsonWriter_isCompact(this))
	{
		JsonWriter_writeNewLine(this);
		JsonWriter_writeIndent(this, this->depth);
	}
	writeJsonEscapedString((CharWriter)this->writeTo, this->writeTo_context, name, name_length);
	JsonWriter_writePropertySeparator(this);
	((JsonWriterFrame *)(this->stack))[frame].count++;
	((JsonWriterFrame *)(this->stack))[frame].expectingValue = true;
}

void JsonWriter_writeNameEscaped(JsonWriter *this, const char *name, uintptr_t name_length)
{
	if ((this->depth == 0))
	{
		return;
	}
	uintptr_t frame = (this->depth - 1);
	if ((((JsonWriterFrame *)(this->stack))[frame].count > 0))
	{
		CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ',');
	}
	if (!JsonWriter_isCompact(this))
	{
		JsonWriter_writeNewLine(this);
		JsonWriter_writeIndent(this, this->depth);
	}
	writeJsonPreEscapedString((CharWriter)this->writeTo, this->writeTo_context, name, name_length);
	JsonWriter_writePropertySeparator(this);
	((JsonWriterFrame *)(this->stack))[frame].count++;
	((JsonWriterFrame *)(this->stack))[frame].expectingValue = true;
}

static void JsonWriter_writePropertySeparator(JsonWriter *this)
{
	if (JsonWriter_isCompact(this))
	{
		CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, ":", 1);
	}
	else
	{
		CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, ": ", 2);
	}
}

void JsonWriter_writeJsonView(JsonWriter *this, JsonView value)
{
	{
		switch (JsonView_getType(&value))
		{
		case JsonType_NULL:
			JsonWriter_writeNull(this);
			goto __switch_break5;
		case JsonType_BOOL:
			JsonWriter_writeBool(this, JsonView_asBool(&value));
			goto __switch_break5;
		case JsonType_NUMBER:
			const char *_elements6;
			uintptr_t _length7;
			_elements6 = JsonView_span(&value, &_length7);
			JsonWriter_writeRaw(this, _elements6, _length7);
			goto __switch_break5;
		case JsonType_STRING:
			const char *_elements8;
			uintptr_t _length9;
			_elements8 = JsonView_asStringEscaped(&value, &_length9);
			JsonWriter_writeEscaped(this, _elements8, _length9);
			goto __switch_break5;
		case JsonType_ARRAY:
			JsonWriter_writeArrayStart(this);
			{
				elementsIter _foreachIter10 = JsonView_elements(value);
				JsonView _foreachCurrent11 = (JsonView){0};
				while (elementsIter_next(&_foreachIter10, &_foreachCurrent11))
				{
					JsonView item = _foreachCurrent11;
					JsonWriter_writeJsonView(this, item);
__foreach_continue12: ;
				}
				elementsIter_destroy(&_foreachIter10);
__foreach_break13: ;
			}
			JsonWriter_writeArrayEnd(this);
			goto __switch_break5;
		case JsonType_OBJECT:
			JsonWriter_writeObjectStart(this);
			{
				propertiesIter _foreachIter14 = JsonView_properties(value);
				JsonProperty _foreachCurrent15 = (JsonProperty){0};
				while (propertiesIter_next(&_foreachIter14, &_foreachCurrent15))
				{
					JsonProperty property = _foreachCurrent15;
					{
						const char *_elements18;
						uintptr_t _length19;
						_elements18 = JsonProperty_getNameEscaped(&property, &_length19);
						JsonWriter_writeNameEscaped(this, _elements18, _length19);
						JsonWriter_writeJsonView(this, JsonProperty_getValue(&property));
					}
__foreach_continue16: ;
				}
				propertiesIter_destroy(&_foreachIter14);
__foreach_break17: ;
			}
			JsonWriter_writeObjectEnd(this);
			goto __switch_break5;
		default:
			JsonWriter_writeNull(this);
			goto __switch_break5;
		}
__switch_break5: ;
	}
}

static void JsonWriter_beforeValue(JsonWriter *this)
{
	if ((this->depth == 0))
	{
		return;
	}
	uintptr_t frame = (this->depth - 1);
	if (((((JsonWriterFrame *)(this->stack))[frame].container == JsonWriterContainer_OBJECT) && ((JsonWriterFrame *)(this->stack))[frame].expectingValue))
	{
		((JsonWriterFrame *)(this->stack))[frame].expectingValue = false;
		return;
	}
	if ((((JsonWriterFrame *)(this->stack))[frame].count > 0))
	{
		CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ',');
	}
	if (!JsonWriter_isCompact(this))
	{
		JsonWriter_writeNewLine(this);
		JsonWriter_writeIndent(this, this->depth);
	}
	((JsonWriterFrame *)(this->stack))[frame].count++;
}

static void JsonWriter_afterValue(JsonWriter *this)
{
}

static void JsonWriter_writeRaw(JsonWriter *this, const char *value, uintptr_t value_length)
{
	JsonWriter_beforeValue(this);
	CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, value, value_length);
	JsonWriter_afterValue(this);
}

static void JsonWriter_push(JsonWriter *this, JsonWriterContainer container)
{
	if ((this->depth >= 32))
	{
		return;
	}
	((JsonWriterFrame *)(this->stack))[this->depth] = (JsonWriterFrame){ container, 0, false };
	this->depth++;
}

static bool JsonWriter_isCompact(JsonWriter *this)
{
	return ((((this->format & JsonFormat_TABS)) == JsonFormat_COMPACT) && ((((uint8_t)(this->format) & (uint8_t)(0x0F))) == 0));
}

static void JsonWriter_writeNewLine(JsonWriter *this)
{
	if ((((this->format & JsonFormat_CRLF)) == JsonFormat_CRLF))
	{
		CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, "\r\n", 2);
	}
	else
	{
		CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '\n');
	}
}

static void JsonWriter_writeIndent(JsonWriter *this, uintptr_t level)
{
	if ((((this->format & JsonFormat_TABS)) == JsonFormat_TABS))
	{
		{
			for (uintptr_t i = 0; (i < level); i++)
			{
				CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '\t');
__for_continue20: ;
			}
__for_break21: ;
		}
		return;
	}
	uintptr_t spaces = (uintptr_t)((((uint8_t)(this->format) & (uint8_t)(0x0F))));
	{
		for (uintptr_t i = 0; (i < (level * spaces)); i++)
		{
			CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ' ');
__for_continue22: ;
		}
__for_break23: ;
	}
}

void JsonWriter_op_initnew(JsonWriter *this, CharWriter writeTo, void *writeTo_context, JsonFormat format)
{
	{
		this->writeTo = writeTo;
		this->writeTo_context = writeTo_context;
	}
	this->format = format;
	memset(this->stack, 0, sizeof(this->stack));
	this->depth = 0;
}

JsonWriter *JsonWriter_create(CharWriter writeTo, void *writeTo_context, JsonFormat format)
{
	JsonWriter *_created0 = (JsonWriter *)(malloc(sizeof(JsonWriter)));
	if ((_created0 != NULL))
	{
		JsonWriter_op_initnew(_created0, (CharWriter)writeTo, writeTo_context, format);
	}
	return _created0;
}

const char *CharArray_unescapedCopy(const char *this, uintptr_t this_length, Allocator **allocator)
{
	uintptr_t size = CharArray_unescapedFormat(this, this_length, 0, 0);
	char *buffer = (char *)(((allocator != NULL) ? (*allocator)->alloc(allocator, (sizeof(char) * size)) : malloc((sizeof(char) * size))));
	uintptr_t buffer_length = size;
	CharArray_unescapedFormat(this, this_length, buffer, buffer_length);
	return (const char*)(buffer);
}

uintptr_t CharArray_unescapedFormat(const char *this, uintptr_t this_length, char *buffer, uintptr_t buffer_length)
{
	return unescapedFormatCore(this, this_length, buffer, buffer_length);
}

static JsonScanResult scanView(const char *range, uintptr_t range_length)
{
	uintptr_t start = skipWhitespace(range, range_length, 0);
	if ((start >= range_length))
	{
		return (JsonScanResult){ JsonType_NONE, .span = 0, .span_length = 0, 0 };
	}
	JsonScanResult result = scanValueStart(&range[start], (range_length - start));
	if (((result.type == JsonType_ERROR) || (result.consumed == 0)))
	{
		return (JsonScanResult){ JsonType_ERROR, .span = &range[start], .span_length = (range_length - start), 0 };
	}
	return (JsonScanResult){ result.type, .span = &range[start], .span_length = result.consumed, (start + result.consumed) };
}

static JsonScanResult scanValueStart(const char *range, uintptr_t range_length)
{
	if ((range_length == 0))
	{
		return (JsonScanResult){ JsonType_NONE, .span = 0, .span_length = 0, 0 };
	}
	char first = range[0];
	if ((first == '"'))
	{
		return scanStringView(range, range_length);
	}
	if ((first == '['))
	{
		return scanContainer(range, range_length, '[', ']', JsonType_ARRAY);
	}
	if ((first == '{'))
	{
		return scanContainer(range, range_length, '{', '}', JsonType_OBJECT);
	}
	if (((first == 't') && rangeStartsWith(range, range_length, "true", 4)))
	{
		return (JsonScanResult){ JsonType_BOOL, .span = range, .span_length = 4, 4 };
	}
	if (((first == 'f') && rangeStartsWith(range, range_length, "false", 5)))
	{
		return (JsonScanResult){ JsonType_BOOL, .span = range, .span_length = 5, 5 };
	}
	if (((first == 'n') && rangeStartsWith(range, range_length, "null", 4)))
	{
		return (JsonScanResult){ JsonType_NULL, .span = range, .span_length = 4, 4 };
	}
	if (isNumberStart(first))
	{
		return scanNumberView(range, range_length);
	}
	return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
}

static JsonScanResult scanStringView(const char *range, uintptr_t range_length)
{
	intptr_t end = findStringEnd(range, range_length, 0);
	if ((end < 0))
	{
		return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
	}
	uintptr_t length = ((uintptr_t)(end) + 1);
	return (JsonScanResult){ JsonType_STRING, .span = range, .span_length = length, length };
}

static JsonScanResult scanNumberView(const char *range, uintptr_t range_length)
{
	uintptr_t i = 0;
	{
		while (((i < range_length) && isNumberChar(range[i])))
		{
			i++;
__while_continue24: ;
		}
__while_break25: ;
	}
	if ((i == 0))
	{
		return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
	}
	double value = 0.0;
	if (!CharArray_tryParseDouble(range, i, &value))
	{
		return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
	}
	return (JsonScanResult){ JsonType_NUMBER, .span = range, .span_length = i, i };
}

static JsonScanResult scanContainer(const char *range, uintptr_t range_length, char open, char close, JsonType type)
{
	uintptr_t depth = 0;
	{
		for (uintptr_t i = 0; (i < range_length); i++)
		{
			char ch = range[i];
			if ((ch == '"'))
			{
				intptr_t endString = findStringEnd(range, range_length, i);
				if ((endString < 0))
				{
					return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
				}
				i = (uintptr_t)(endString);
				goto __for_continue26;
			}
			if ((ch == open))
			{
				depth++;
			}
			else
			{
				if ((ch == close))
				{
					if ((depth == 0))
					{
						return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
					}
					depth--;
					if ((depth == 0))
					{
						uintptr_t length = (i + 1);
						return (JsonScanResult){ type, .span = range, .span_length = length, length };
					}
				}
			}
__for_continue26: ;
		}
__for_break27: ;
	}
	return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
}

static JsonPropertyScanResult scanProperty(const char *range, uintptr_t range_length)
{
	uintptr_t start = skipWhitespace(range, range_length, 0);
	if (((start >= range_length) || (range[start] != '"')))
	{
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	JsonScanResult name = scanStringView(&range[start], (range_length - start));
	if ((name.type != JsonType_STRING))
	{
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	uintptr_t colon = skipWhitespace(range, range_length, (start + name.consumed));
	if (((colon >= range_length) || (range[colon] != ':')))
	{
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	uintptr_t valueStart = skipWhitespace(range, range_length, (colon + 1));
	if ((valueStart >= range_length))
	{
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	JsonScanResult value = scanView(&range[valueStart], (range_length - valueStart));
	if (((value.type == JsonType_ERROR) || (value.consumed == 0)))
	{
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	uintptr_t consumed = (valueStart + value.consumed);
	return (JsonPropertyScanResult){ true, .span = &range[start], .span_length = (consumed - start), .name = &range[start], .name_length = name.consumed, .value = &range[valueStart], .value_length = value.consumed, consumed };
}

static intptr_t findStringEnd(const char *range, uintptr_t range_length, uintptr_t start)
{
	if (((start >= range_length) || (range[start] != '"')))
	{
		return -1;
	}
	bool isEscaped = false;
	{
		for (uintptr_t i = (start + 1); (i < range_length); i++)
		{
			char ch = range[i];
			if (isEscaped)
			{
				isEscaped = false;
				goto __for_continue28;
			}
			if ((ch == '\\'))
			{
				isEscaped = true;
				goto __for_continue28;
			}
			if ((ch == '"'))
			{
				return (intptr_t)(i);
			}
__for_continue28: ;
		}
__for_break29: ;
	}
	return -1;
}

static uintptr_t skipWhitespace(const char *range, uintptr_t range_length, uintptr_t start)
{
	uintptr_t i = start;
	{
		while (((i < range_length) && isJsonWhitespace(range[i])))
		{
			i++;
__while_continue30: ;
		}
__while_break31: ;
	}
	return i;
}

static bool isJsonWhitespace(char ch)
{
	return ((((ch == ' ') || (ch == '\t')) || (ch == '\n')) || (ch == '\r'));
}

static bool rangeStartsWith(const char *range, uintptr_t range_length, const char *prefix, uintptr_t prefix_length)
{
	if ((range_length < prefix_length))
	{
		return false;
	}
	{
		for (uintptr_t i = 0; (i < prefix_length); i++)
		{
			if ((range[i] != prefix[i]))
			{
				return false;
			}
__for_continue32: ;
		}
__for_break33: ;
	}
	return true;
}

static bool isNumberStart(char ch)
{
	return ((ch == '-') || (((ch >= '0') && (ch <= '9'))));
}

static bool isNumberChar(char ch)
{
	return (((((ch == '-') || (ch == '+')) || (ch == '.')) || (ch == '_')) || (((ch >= '0') && (ch <= '9'))));
}

static void writeJsonEscapedString(CharWriter writer, void *writer_context, const char *value, uintptr_t value_length)
{
	CharWriter_writeChar((CharWriter)writer, writer_context, '"');
	{
		for (uintptr_t i = 0; (i < value_length); i++)
		{
			char ch = value[i];
			if ((ch == '"'))
			{
				CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\\"", 2);
			}
			else
			{
				if ((ch == '\\'))
				{
					CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\\\", 2);
				}
				else
				{
					if ((ch == '\n'))
					{
						CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\n", 2);
					}
					else
					{
						if ((ch == '\r'))
						{
							CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\r", 2);
						}
						else
						{
							if ((ch == '\t'))
							{
								CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\t", 2);
							}
							else
							{
								CharWriter_writeChar((CharWriter)writer, writer_context, ch);
							}
						}
					}
				}
			}
__for_continue34: ;
		}
__for_break35: ;
	}
	CharWriter_writeChar((CharWriter)writer, writer_context, '"');
}

static void writeJsonPreEscapedString(CharWriter writer, void *writer_context, const char *value, uintptr_t value_length)
{
	CharWriter_writeChar((CharWriter)writer, writer_context, '"');
	CharWriter_writeCharArray((CharWriter)writer, writer_context, value, value_length);
	CharWriter_writeChar((CharWriter)writer, writer_context, '"');
}

static uintptr_t unescapedFormatCore(const char *value, uintptr_t value_length, char *buffer, uintptr_t buffer_length)
{
	uintptr_t required = (unescapedLength(value, value_length) + 1);
	if ((buffer_length < required))
	{
		return required;
	}
	uintptr_t written = 0;
	bool isEscaped = false;
	{
		for (uintptr_t i = 0; (i < value_length); i++)
		{
			char ch = value[i];
			if (isEscaped)
			{
				buffer[written] = unescapeChar(ch);
				written++;
				isEscaped = false;
				goto __for_continue36;
			}
			if ((ch == '\\'))
			{
				isEscaped = true;
				goto __for_continue36;
			}
			buffer[written] = ch;
			written++;
__for_continue36: ;
		}
__for_break37: ;
	}
	buffer[written] = '\0';
	return required;
}

static uintptr_t unescapedLength(const char *value, uintptr_t value_length)
{
	uintptr_t length = 0;
	bool isEscaped = false;
	{
		for (uintptr_t i = 0; (i < value_length); i++)
		{
			char ch = value[i];
			if (isEscaped)
			{
				length++;
				isEscaped = false;
				goto __for_continue38;
			}
			if ((ch == '\\'))
			{
				isEscaped = true;
				goto __for_continue38;
			}
			length++;
__for_continue38: ;
		}
__for_break39: ;
	}
	return length;
}

static char unescapeChar(char ch)
{
	if ((ch == 'n'))
	{
		return '\n';
	}
	if ((ch == 'r'))
	{
		return '\r';
	}
	if ((ch == 't'))
	{
		return '\t';
	}
	if ((ch == 'b'))
	{
		return '\b';
	}
	if ((ch == 'f'))
	{
		return '\f';
	}
	return ch;
}

bool elementsIter_next(elementsIter *this, JsonView *current)
{
	if ((this->__state == -1))
	{
		return false;
	}
	if ((this->__state == 1))
	{
		goto __iter_resume1;
	}
	if ((this->__state == 2))
	{
		goto __iter_resume2;
	}
	if ((JsonView_getType(&this->__iter_this) != JsonType_ARRAY))
	{
		this->__state = -1;
		return false;
	}
	{
		this->value = JsonView_span(&this->__iter_this, &this->value_length);
	}
	if ((this->value_length < 2))
	{
		this->__state = -1;
		return false;
	}
	this->index = 1;
	{
		while (true)
		{
			this->i = skipWhitespace(this->value, this->value_length, this->index);
			if (((this->i >= this->value_length) || (this->value[this->i] == ']')))
			{
				this->__state = -1;
				return false;
			}
			{
				this->itemRange = &this->value[this->i];
				this->itemRange_length = (this->value_length - this->i);
			}
			this->result = scanView(this->itemRange, this->itemRange_length);
			*current = (JsonView){ .range = this->itemRange, .range_length = this->itemRange_length };
			this->__state = 1;
			return true;
__iter_resume1: ;
			;
			if (((this->result.type == JsonType_ERROR) || (this->result.consumed == 0)))
			{
				this->__state = -1;
				return false;
			}
			this->nextIndex = skipWhitespace(this->value, this->value_length, (this->i + this->result.consumed));
			if (((this->nextIndex < this->value_length) && (this->value[this->nextIndex] == ',')))
			{
				this->index = (this->nextIndex + 1);
			}
			else
			{
				if (((this->nextIndex < this->value_length) && (this->value[this->nextIndex] == ']')))
				{
					this->__state = -1;
					return false;
				}
				else
				{
					if ((this->nextIndex < this->value_length))
					{
						{
							this->errorRange = &this->value[this->nextIndex];
							this->errorRange_length = (this->value_length - this->nextIndex);
						}
						if ((scanView(this->errorRange, this->errorRange_length).type == JsonType_ERROR))
						{
							*current = (JsonView){ .range = this->errorRange, .range_length = this->errorRange_length };
							this->__state = 2;
							return true;
__iter_resume2: ;
							;
						}
					}
					this->__state = -1;
					return false;
				}
			}
__while_continue40: ;
		}
__while_break41: ;
	}
	this->__state = -1;
	return false;
}

void elementsIter_destroy(elementsIter *this)
{
	if ((this->__state != -1))
	{
		this->__state = -1;
	}
}

bool elementsIter_iter(void *ctx, JsonView *current)
{
	elementsIter *state = (elementsIter *)(ctx);
	if ((current == NULL))
	{
		elementsIter_destroy(state);
		return false;
	}
	return elementsIter_next(state, current);
}

bool propertiesIter_next(propertiesIter *this, JsonProperty *current)
{
	if ((this->__state == -1))
	{
		return false;
	}
	if ((this->__state == 1))
	{
		goto __iter_resume1;
	}
	if ((this->__state == 2))
	{
		goto __iter_resume2;
	}
	if ((JsonView_getType(&this->__iter_this) != JsonType_OBJECT))
	{
		this->__state = -1;
		return false;
	}
	{
		this->value = JsonView_span(&this->__iter_this, &this->value_length);
	}
	if ((this->value_length < 2))
	{
		this->__state = -1;
		return false;
	}
	this->index = 1;
	{
		while (true)
		{
			this->i = skipWhitespace(this->value, this->value_length, this->index);
			if (((this->i >= this->value_length) || (this->value[this->i] == '}')))
			{
				this->__state = -1;
				return false;
			}
			{
				this->propertyRange = &this->value[this->i];
				this->propertyRange_length = (this->value_length - this->i);
			}
			this->result = scanProperty(this->propertyRange, this->propertyRange_length);
			*current = (JsonProperty){ .range = this->propertyRange, .range_length = this->propertyRange_length };
			this->__state = 1;
			return true;
__iter_resume1: ;
			;
			if ((!this->result.valid || (this->result.consumed == 0)))
			{
				this->__state = -1;
				return false;
			}
			this->nextIndex = skipWhitespace(this->value, this->value_length, (this->i + this->result.consumed));
			if (((this->nextIndex < this->value_length) && (this->value[this->nextIndex] == ',')))
			{
				this->index = (this->nextIndex + 1);
			}
			else
			{
				if (((this->nextIndex < this->value_length) && (this->value[this->nextIndex] == '}')))
				{
					this->__state = -1;
					return false;
				}
				else
				{
					if ((this->nextIndex < this->value_length))
					{
						{
							this->errorRange = &this->value[this->nextIndex];
							this->errorRange_length = (this->value_length - this->nextIndex);
						}
						if (!scanProperty(this->errorRange, this->errorRange_length).valid)
						{
							*current = (JsonProperty){ .range = this->errorRange, .range_length = this->errorRange_length };
							this->__state = 2;
							return true;
__iter_resume2: ;
							;
						}
					}
					this->__state = -1;
					return false;
				}
			}
__while_continue42: ;
		}
__while_break43: ;
	}
	this->__state = -1;
	return false;
}

void propertiesIter_destroy(propertiesIter *this)
{
	if ((this->__state != -1))
	{
		this->__state = -1;
	}
}

bool propertiesIter_iter(void *ctx, JsonProperty *current)
{
	propertiesIter *state = (propertiesIter *)(ctx);
	if ((current == NULL))
	{
		propertiesIter_destroy(state);
		return false;
	}
	return propertiesIter_next(state, current);
}

