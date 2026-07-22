#include "ext_json_private.h"

/* Private file declarations. */
void JsonWriter_writePropertySeparator(JsonWriter *this);
void JsonWriter_beforeValue(JsonWriter *this);
void JsonWriter_afterValue(JsonWriter *this);
void JsonWriter_writeRaw(JsonWriter *this, const char *value, uintptr_t value_length);
void JsonWriter_push(JsonWriter *this, JsonWriterContainer container);
bool JsonWriter_isCompact(JsonWriter *this);
void JsonWriter_writeNewLine(JsonWriter *this);
void JsonWriter_writeIndent(JsonWriter *this, uintptr_t level);
JsonScanResult scanView(const char *range, uintptr_t range_length);
JsonScanResult scanValueStart(const char *range, uintptr_t range_length);
JsonScanResult scanStringView(const char *range, uintptr_t range_length);
JsonScanResult scanNumberView(const char *range, uintptr_t range_length);
JsonScanResult scanContainer(const char *range, uintptr_t range_length, char open, char close, JsonType type);
JsonPropertyScanResult scanProperty(const char *range, uintptr_t range_length);
intptr_t findStringEnd(const char *range, uintptr_t range_length, uintptr_t start);
uintptr_t skipWhitespace(const char *range, uintptr_t range_length, uintptr_t start);
bool isJsonWhitespace(char ch);
bool rangeStartsWith(const char *range, uintptr_t range_length, const char *prefix, uintptr_t prefix_length);
bool isNumberStart(char ch);
bool isNumberChar(char ch);
void writeJsonEscapedString(CharWriter writer, void *writer_context, const char *value, uintptr_t value_length);
void writeJsonPreEscapedString(CharWriter writer, void *writer_context, const char *value, uintptr_t value_length);
uintptr_t unescapedFormatCore(const char *value, uintptr_t value_length, char *buffer, uintptr_t buffer_length);
uintptr_t unescapedLength(const char *value, uintptr_t value_length);
char unescapeChar(char ch);

const char *JsonView_span(JsonView *this, uintptr_t *result_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[0]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[1]++;
	JsonScanResult result = scanView(this->range, this->range_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[2]++;
	if (((result.type == JsonType_ERROR) || (result.type == JsonType_NONE)))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[3]++;
		(*result_length) = 0;
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[3]++;
		return 0;
	}
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[4]++;
		(*result_length) = result.span_length;
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[4]++;
		return result.span;
	}
}

JsonType JsonView_getType(const JsonView *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[5]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[6]++;
	return scanView(this->range, this->range_length).type;
}

bool JsonView_isNull(JsonView *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[7]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[8]++;
	return (JsonView_getType((const JsonView *)(this)) == JsonType_NULL);
}

bool JsonView_isTrue(JsonView *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[9]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[10]++;
	const char *value;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[10]++;
	uintptr_t value_length;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[10]++;
	value = JsonView_span(this, &value_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[11]++;
	return ((value_length == 4) && (CharArray_compareTo(value, value_length, "true", 4, false) == 0));
}

bool JsonView_isFalse(JsonView *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[12]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[13]++;
	const char *value;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[13]++;
	uintptr_t value_length;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[13]++;
	value = JsonView_span(this, &value_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[14]++;
	return ((value_length == 5) && (CharArray_compareTo(value, value_length, "false", 5, false) == 0));
}

double JsonView_asDouble(JsonView *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[15]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[16]++;
	double value = 0.0;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[17]++;
	if ((JsonView_getType((const JsonView *)(this)) != JsonType_NUMBER))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[18]++;
		return 0.0;
	}
	const char *_elements1;
	uintptr_t _length2;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[19]++;
	_elements1 = JsonView_span(this, &_length2);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[19]++;
	CharArray_tryParseDouble(_elements1, _length2, &value);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[20]++;
	return value;
}

bool JsonView_asBool(JsonView *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[21]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[22]++;
	return JsonView_isTrue(this);
}

int32_t JsonView_asInt(JsonView *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[23]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[24]++;
	int32_t value = 0;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[25]++;
	if ((JsonView_getType((const JsonView *)(this)) != JsonType_NUMBER))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[26]++;
		return 0;
	}
	const char *_elements3;
	uintptr_t _length4;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[27]++;
	_elements3 = JsonView_span(this, &_length4);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[27]++;
	CharArray_tryParseInt(_elements3, _length4, &value);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[28]++;
	return value;
}

const char *JsonView_asStringEscaped(JsonView *this, uintptr_t *result_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[29]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[30]++;
	const char *value;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[30]++;
	uintptr_t value_length;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[30]++;
	value = JsonView_span(this, &value_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[31]++;
	if ((((value_length < 2) || (value[0] != '"')) || (value[(value_length - 1)] != '"')))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[32]++;
		(*result_length) = 0;
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[32]++;
		return 0;
	}
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[33]++;
		(*result_length) = (value_length - 2);
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[33]++;
		return &value[1];
	}
}

elementsIter JsonView_elements(JsonView this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[34]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[35]++;
	return (elementsIter){ .__state = 0, .__iter_this = this };
}

propertiesIter JsonView_properties(JsonView this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[36]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[37]++;
	return (propertiesIter){ .__state = 0, .__iter_this = this };
}

const char *JsonProperty_span(JsonProperty *this, uintptr_t *result_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[38]++;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[39]++;
		(*result_length) = scanProperty(this->range, this->range_length).span_length;
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[39]++;
		return scanProperty(this->range, this->range_length).span;
	}
}

const char *JsonProperty_getNameEscaped(const JsonProperty *this, uintptr_t *result_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[40]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[41]++;
	JsonPropertyScanResult result = scanProperty(this->range, this->range_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[42]++;
	if ((!result.valid || (result.name_length < 2)))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[43]++;
		(*result_length) = 0;
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[43]++;
		return 0;
	}
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[44]++;
		(*result_length) = (result.name_length - 2);
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[44]++;
		return &result.name[1];
	}
}

JsonView JsonProperty_getValue(const JsonProperty *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[45]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[46]++;
	JsonPropertyScanResult result = scanProperty(this->range, this->range_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[47]++;
	if (!result.valid)
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[48]++;
		return (JsonView){ .range = this->range, .range_length = this->range_length };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[49]++;
	return (JsonView){ .range = result.value, .range_length = result.value_length };
}

void JsonWriter_writeNull(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[50]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[51]++;
	JsonWriter_beforeValue(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[52]++;
	CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, "null", 4);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[53]++;
	JsonWriter_afterValue(this);
}

void JsonWriter_writeInt(JsonWriter *this, int32_t value)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[54]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[55]++;
	JsonWriter_beforeValue(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[56]++;
	CharWriter_writeInt((CharWriter)this->writeTo, this->writeTo_context, value);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[57]++;
	JsonWriter_afterValue(this);
}

void JsonWriter_writeBool(JsonWriter *this, bool value)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[58]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[59]++;
	JsonWriter_beforeValue(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[60]++;
	CharWriter_writeBool((CharWriter)this->writeTo, this->writeTo_context, value);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[61]++;
	JsonWriter_afterValue(this);
}

void JsonWriter_writeDouble(JsonWriter *this, double value)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[62]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[63]++;
	JsonWriter_beforeValue(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[64]++;
	CharWriter_writeDouble((CharWriter)this->writeTo, this->writeTo_context, value);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[65]++;
	JsonWriter_afterValue(this);
}

void JsonWriter_writeCharArray(JsonWriter *this, const char *value, uintptr_t value_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[66]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[67]++;
	JsonWriter_beforeValue(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[68]++;
	writeJsonEscapedString((CharWriter)this->writeTo, this->writeTo_context, value, value_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[69]++;
	JsonWriter_afterValue(this);
}

void JsonWriter_writeString(JsonWriter *this, const char *value)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[70]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[71]++;
	JsonWriter_writeEscaped(this, value, String_getLength(value));
}

void JsonWriter_writeEscaped(JsonWriter *this, const char *value, uintptr_t value_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[72]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[73]++;
	JsonWriter_beforeValue(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[74]++;
	writeJsonPreEscapedString((CharWriter)this->writeTo, this->writeTo_context, value, value_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[75]++;
	JsonWriter_afterValue(this);
}

void JsonWriter_writeArrayStart(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[76]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[77]++;
	JsonWriter_beforeValue(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[78]++;
	CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '[');
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[79]++;
	JsonWriter_push(this, JsonWriterContainer_ARRAY);
}

void JsonWriter_writeArrayEnd(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[80]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[81]++;
	if ((this->depth == 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[82]++;
		return;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[83]++;
	this->depth--;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[84]++;
	if ((!JsonWriter_isCompact(this) && (((JsonWriterFrame *)(this->stack))[this->depth].count > 0)))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[85]++;
		JsonWriter_writeNewLine(this);
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[86]++;
		JsonWriter_writeIndent(this, this->depth);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[87]++;
	CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ']');
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[88]++;
	JsonWriter_afterValue(this);
}

void JsonWriter_writeObjectStart(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[89]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[90]++;
	JsonWriter_beforeValue(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[91]++;
	CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '{');
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[92]++;
	JsonWriter_push(this, JsonWriterContainer_OBJECT);
}

void JsonWriter_writeObjectEnd(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[93]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[94]++;
	if ((this->depth == 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[95]++;
		return;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[96]++;
	this->depth--;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[97]++;
	if ((!JsonWriter_isCompact(this) && (((JsonWriterFrame *)(this->stack))[this->depth].count > 0)))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[98]++;
		JsonWriter_writeNewLine(this);
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[99]++;
		JsonWriter_writeIndent(this, this->depth);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[100]++;
	CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '}');
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[101]++;
	JsonWriter_afterValue(this);
}

void JsonWriter_writeName(JsonWriter *this, const char *name, uintptr_t name_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[102]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[103]++;
	if ((this->depth == 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[104]++;
		return;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[105]++;
	uintptr_t frame = (this->depth - 1);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[106]++;
	if ((((JsonWriterFrame *)(this->stack))[frame].count > 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[107]++;
		CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ',');
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[108]++;
	if (!JsonWriter_isCompact(this))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[109]++;
		JsonWriter_writeNewLine(this);
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[110]++;
		JsonWriter_writeIndent(this, this->depth);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[111]++;
	writeJsonEscapedString((CharWriter)this->writeTo, this->writeTo_context, name, name_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[112]++;
	JsonWriter_writePropertySeparator(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[113]++;
	((JsonWriterFrame *)(this->stack))[frame].count++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[114]++;
	((JsonWriterFrame *)(this->stack))[frame].expectingValue = true;
}

void JsonWriter_writeNameEscaped(JsonWriter *this, const char *name, uintptr_t name_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[115]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[116]++;
	if ((this->depth == 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[117]++;
		return;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[118]++;
	uintptr_t frame = (this->depth - 1);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[119]++;
	if ((((JsonWriterFrame *)(this->stack))[frame].count > 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[120]++;
		CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ',');
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[121]++;
	if (!JsonWriter_isCompact(this))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[122]++;
		JsonWriter_writeNewLine(this);
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[123]++;
		JsonWriter_writeIndent(this, this->depth);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[124]++;
	writeJsonPreEscapedString((CharWriter)this->writeTo, this->writeTo_context, name, name_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[125]++;
	JsonWriter_writePropertySeparator(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[126]++;
	((JsonWriterFrame *)(this->stack))[frame].count++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[127]++;
	((JsonWriterFrame *)(this->stack))[frame].expectingValue = true;
}

void JsonWriter_writePropertySeparator(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[128]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[129]++;
	if (JsonWriter_isCompact(this))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[130]++;
		CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, ":", 1);
	}
	else
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[131]++;
		CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, ": ", 2);
	}
}

void JsonWriter_writeJsonView(JsonWriter *this, JsonView value)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[132]++;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[133]++;
		switch (JsonView_getType(&value))
		{
		case JsonType_NULL:
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[134]++;
			JsonWriter_writeNull(this);
			goto __switch_break5;
		case JsonType_BOOL:
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[135]++;
			JsonWriter_writeBool(this, JsonView_asBool(&value));
			goto __switch_break5;
		case JsonType_NUMBER:
			const char *_elements6;
			uintptr_t _length7;
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[136]++;
			_elements6 = JsonView_span(&value, &_length7);
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[136]++;
			JsonWriter_writeRaw(this, _elements6, _length7);
			goto __switch_break5;
		case JsonType_STRING:
			const char *_elements8;
			uintptr_t _length9;
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[137]++;
			_elements8 = JsonView_asStringEscaped(&value, &_length9);
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[137]++;
			JsonWriter_writeEscaped(this, _elements8, _length9);
			goto __switch_break5;
		case JsonType_ARRAY:
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[138]++;
			JsonWriter_writeArrayStart(this);
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[139]++;
				elementsIter _foreachIter10 = JsonView_elements(value);
				JsonView _foreachCurrent11 = (JsonView){0};
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[139]++;
				while (elementsIter_next(&_foreachIter10, &_foreachCurrent11))
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[139]++;
					JsonView item = _foreachCurrent11;
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[140]++;
					JsonWriter_writeJsonView(this, item);
__foreach_continue12: ;
				}
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[139]++;
				elementsIter_destroy(&_foreachIter10);
__foreach_break13: ;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[141]++;
			JsonWriter_writeArrayEnd(this);
			goto __switch_break5;
		case JsonType_OBJECT:
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[142]++;
			JsonWriter_writeObjectStart(this);
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[143]++;
				propertiesIter _foreachIter14 = JsonView_properties(value);
				JsonProperty _foreachCurrent15 = (JsonProperty){0};
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[143]++;
				while (propertiesIter_next(&_foreachIter14, &_foreachCurrent15))
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[143]++;
					JsonProperty property = _foreachCurrent15;
					{
						const char *_elements18;
						uintptr_t _length19;
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[144]++;
						_elements18 = JsonProperty_getNameEscaped(&property, &_length19);
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[144]++;
						JsonWriter_writeNameEscaped(this, _elements18, _length19);
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[145]++;
						JsonWriter_writeJsonView(this, JsonProperty_getValue(&property));
					}
__foreach_continue16: ;
				}
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[143]++;
				propertiesIter_destroy(&_foreachIter14);
__foreach_break17: ;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[146]++;
			JsonWriter_writeObjectEnd(this);
			goto __switch_break5;
		default:
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[147]++;
			JsonWriter_writeNull(this);
			goto __switch_break5;
		}
__switch_break5: ;
	}
}

void JsonWriter_beforeValue(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[148]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[149]++;
	if ((this->depth == 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[150]++;
		return;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[151]++;
	uintptr_t frame = (this->depth - 1);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[152]++;
	if (((((JsonWriterFrame *)(this->stack))[frame].container == JsonWriterContainer_OBJECT) && ((JsonWriterFrame *)(this->stack))[frame].expectingValue))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[153]++;
		((JsonWriterFrame *)(this->stack))[frame].expectingValue = false;
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[154]++;
		return;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[155]++;
	if ((((JsonWriterFrame *)(this->stack))[frame].count > 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[156]++;
		CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ',');
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[157]++;
	if (!JsonWriter_isCompact(this))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[158]++;
		JsonWriter_writeNewLine(this);
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[159]++;
		JsonWriter_writeIndent(this, this->depth);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[160]++;
	((JsonWriterFrame *)(this->stack))[frame].count++;
}

void JsonWriter_afterValue(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[161]++;
}

void JsonWriter_writeRaw(JsonWriter *this, const char *value, uintptr_t value_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[162]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[163]++;
	JsonWriter_beforeValue(this);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[164]++;
	CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, value, value_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[165]++;
	JsonWriter_afterValue(this);
}

void JsonWriter_push(JsonWriter *this, JsonWriterContainer container)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[166]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[167]++;
	if ((this->depth >= 32))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[168]++;
		return;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[169]++;
	((JsonWriterFrame *)(this->stack))[this->depth] = (JsonWriterFrame){ container, 0, false };
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[170]++;
	this->depth++;
}

bool JsonWriter_isCompact(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[171]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[172]++;
	return ((((this->format & JsonFormat_TABS)) == JsonFormat_COMPACT) && ((((uint8_t)(this->format) & (uint8_t)(0x0F))) == 0));
}

void JsonWriter_writeNewLine(JsonWriter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[173]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[174]++;
	if ((((this->format & JsonFormat_CRLF)) == JsonFormat_CRLF))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[175]++;
		CharWriter_writeCharArray((CharWriter)this->writeTo, this->writeTo_context, "\r\n", 2);
	}
	else
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[176]++;
		CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '\n');
	}
}

void JsonWriter_writeIndent(JsonWriter *this, uintptr_t level)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[177]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[178]++;
	if ((((this->format & JsonFormat_TABS)) == JsonFormat_TABS))
	{
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[179]++;
			for (uintptr_t i = 0; (i < level); i++)
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[180]++;
				CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, '\t');
__for_continue20: ;
			}
__for_break21: ;
		}
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[181]++;
		return;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[182]++;
	uintptr_t spaces = (uintptr_t)((((uint8_t)(this->format) & (uint8_t)(0x0F))));
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[183]++;
		for (uintptr_t i = 0; (i < (level * spaces)); i++)
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[184]++;
			CharWriter_writeChar((CharWriter)this->writeTo, this->writeTo_context, ' ');
__for_continue22: ;
		}
__for_break23: ;
	}
}

void JsonWriter_op_initnew(JsonWriter *this, CharWriter writeTo, void *writeTo_context, JsonFormat format)
{
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[185]++;
		this->writeTo = writeTo;
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[185]++;
		this->writeTo_context = writeTo_context;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[186]++;
	this->format = format;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[187]++;
	memset(this->stack, 0, sizeof(this->stack));
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[188]++;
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
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[189]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[190]++;
	uintptr_t size = CharArray_unescapedFormat(this, this_length, 0, 0);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[191]++;
	char *buffer = (char *)(((allocator != NULL) ? (*allocator)->alloc(allocator, (sizeof(char) * size)) : malloc((sizeof(char) * size))));
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[191]++;
	uintptr_t buffer_length = size;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[192]++;
	CharArray_unescapedFormat(this, this_length, buffer, buffer_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[193]++;
	return (const char*)(buffer);
}

uintptr_t CharArray_unescapedFormat(const char *this, uintptr_t this_length, char *buffer, uintptr_t buffer_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[194]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[195]++;
	return unescapedFormatCore(this, this_length, buffer, buffer_length);
}

JsonScanResult scanView(const char *range, uintptr_t range_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[196]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[197]++;
	uintptr_t start = skipWhitespace(range, range_length, 0);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[198]++;
	if ((start >= range_length))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[199]++;
		return (JsonScanResult){ JsonType_NONE, .span = 0, .span_length = 0, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[200]++;
	JsonScanResult result = scanValueStart(&range[start], (range_length - start));
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[201]++;
	if (((result.type == JsonType_ERROR) || (result.consumed == 0)))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[202]++;
		return (JsonScanResult){ JsonType_ERROR, .span = &range[start], .span_length = (range_length - start), 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[203]++;
	return (JsonScanResult){ result.type, .span = &range[start], .span_length = result.consumed, (start + result.consumed) };
}

JsonScanResult scanValueStart(const char *range, uintptr_t range_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[204]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[205]++;
	if ((range_length == 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[206]++;
		return (JsonScanResult){ JsonType_NONE, .span = 0, .span_length = 0, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[207]++;
	char first = range[0];
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[208]++;
	if ((first == '"'))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[209]++;
		return scanStringView(range, range_length);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[210]++;
	if ((first == '['))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[211]++;
		return scanContainer(range, range_length, '[', ']', JsonType_ARRAY);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[212]++;
	if ((first == '{'))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[213]++;
		return scanContainer(range, range_length, '{', '}', JsonType_OBJECT);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[214]++;
	if (((first == 't') && rangeStartsWith(range, range_length, "true", 4)))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[215]++;
		return (JsonScanResult){ JsonType_BOOL, .span = range, .span_length = 4, 4 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[216]++;
	if (((first == 'f') && rangeStartsWith(range, range_length, "false", 5)))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[217]++;
		return (JsonScanResult){ JsonType_BOOL, .span = range, .span_length = 5, 5 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[218]++;
	if (((first == 'n') && rangeStartsWith(range, range_length, "null", 4)))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[219]++;
		return (JsonScanResult){ JsonType_NULL, .span = range, .span_length = 4, 4 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[220]++;
	if (isNumberStart(first))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[221]++;
		return scanNumberView(range, range_length);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[222]++;
	return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
}

JsonScanResult scanStringView(const char *range, uintptr_t range_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[223]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[224]++;
	intptr_t end = findStringEnd(range, range_length, 0);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[225]++;
	if ((end < 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[226]++;
		return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[227]++;
	uintptr_t length = ((uintptr_t)(end) + 1);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[228]++;
	return (JsonScanResult){ JsonType_STRING, .span = range, .span_length = length, length };
}

JsonScanResult scanNumberView(const char *range, uintptr_t range_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[229]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[230]++;
	uintptr_t i = 0;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[231]++;
		while (((i < range_length) && isNumberChar(range[i])))
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[232]++;
			i++;
__while_continue24: ;
		}
__while_break25: ;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[233]++;
	if ((i == 0))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[234]++;
		return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[235]++;
	double value = 0.0;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[236]++;
	if (!CharArray_tryParseDouble(range, i, &value))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[237]++;
		return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[238]++;
	return (JsonScanResult){ JsonType_NUMBER, .span = range, .span_length = i, i };
}

JsonScanResult scanContainer(const char *range, uintptr_t range_length, char open, char close, JsonType type)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[239]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[240]++;
	uintptr_t depth = 0;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[241]++;
		for (uintptr_t i = 0; (i < range_length); i++)
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[242]++;
			char ch = range[i];
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[243]++;
			if ((ch == '"'))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[244]++;
				intptr_t endString = findStringEnd(range, range_length, i);
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[245]++;
				if ((endString < 0))
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[246]++;
					return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
				}
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[247]++;
				i = (uintptr_t)(endString);
				goto __for_continue26;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[248]++;
			if ((ch == open))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[249]++;
				depth++;
			}
			else
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[250]++;
				if ((ch == close))
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[251]++;
					if ((depth == 0))
					{
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[252]++;
						return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
					}
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[253]++;
					depth--;
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[254]++;
					if ((depth == 0))
					{
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[255]++;
						uintptr_t length = (i + 1);
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[256]++;
						return (JsonScanResult){ type, .span = range, .span_length = length, length };
					}
				}
			}
__for_continue26: ;
		}
__for_break27: ;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[257]++;
	return (JsonScanResult){ JsonType_ERROR, .span = range, .span_length = range_length, 0 };
}

JsonPropertyScanResult scanProperty(const char *range, uintptr_t range_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[258]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[259]++;
	uintptr_t start = skipWhitespace(range, range_length, 0);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[260]++;
	if (((start >= range_length) || (range[start] != '"')))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[261]++;
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[262]++;
	JsonScanResult name = scanStringView(&range[start], (range_length - start));
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[263]++;
	if ((name.type != JsonType_STRING))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[264]++;
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[265]++;
	uintptr_t colon = skipWhitespace(range, range_length, (start + name.consumed));
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[266]++;
	if (((colon >= range_length) || (range[colon] != ':')))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[267]++;
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[268]++;
	uintptr_t valueStart = skipWhitespace(range, range_length, (colon + 1));
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[269]++;
	if ((valueStart >= range_length))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[270]++;
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[271]++;
	JsonScanResult value = scanView(&range[valueStart], (range_length - valueStart));
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[272]++;
	if (((value.type == JsonType_ERROR) || (value.consumed == 0)))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[273]++;
		return (JsonPropertyScanResult){ false, .span = 0, .span_length = 0, .name = 0, .name_length = 0, .value = 0, .value_length = 0, 0 };
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[274]++;
	uintptr_t consumed = (valueStart + value.consumed);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[275]++;
	return (JsonPropertyScanResult){ true, .span = &range[start], .span_length = (consumed - start), .name = &range[start], .name_length = name.consumed, .value = &range[valueStart], .value_length = value.consumed, consumed };
}

intptr_t findStringEnd(const char *range, uintptr_t range_length, uintptr_t start)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[276]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[277]++;
	if (((start >= range_length) || (range[start] != '"')))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[278]++;
		return -1;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[279]++;
	bool isEscaped = false;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[280]++;
		for (uintptr_t i = (start + 1); (i < range_length); i++)
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[281]++;
			char ch = range[i];
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[282]++;
			if (isEscaped)
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[283]++;
				isEscaped = false;
				goto __for_continue28;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[284]++;
			if ((ch == '\\'))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[285]++;
				isEscaped = true;
				goto __for_continue28;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[286]++;
			if ((ch == '"'))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[287]++;
				return (intptr_t)(i);
			}
__for_continue28: ;
		}
__for_break29: ;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[288]++;
	return -1;
}

uintptr_t skipWhitespace(const char *range, uintptr_t range_length, uintptr_t start)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[289]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[290]++;
	uintptr_t i = start;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[291]++;
		while (((i < range_length) && isJsonWhitespace(range[i])))
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[292]++;
			i++;
__while_continue30: ;
		}
__while_break31: ;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[293]++;
	return i;
}

bool isJsonWhitespace(char ch)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[294]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[295]++;
	return ((((ch == ' ') || (ch == '\t')) || (ch == '\n')) || (ch == '\r'));
}

bool rangeStartsWith(const char *range, uintptr_t range_length, const char *prefix, uintptr_t prefix_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[296]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[297]++;
	if ((range_length < prefix_length))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[298]++;
		return false;
	}
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[299]++;
		for (uintptr_t i = 0; (i < prefix_length); i++)
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[300]++;
			if ((range[i] != prefix[i]))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[301]++;
				return false;
			}
__for_continue32: ;
		}
__for_break33: ;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[302]++;
	return true;
}

bool isNumberStart(char ch)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[303]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[304]++;
	return ((ch == '-') || (((ch >= '0') && (ch <= '9'))));
}

bool isNumberChar(char ch)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[305]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[306]++;
	return (((((ch == '-') || (ch == '+')) || (ch == '.')) || (ch == '_')) || (((ch >= '0') && (ch <= '9'))));
}

void writeJsonEscapedString(CharWriter writer, void *writer_context, const char *value, uintptr_t value_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[307]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[308]++;
	CharWriter_writeChar((CharWriter)writer, writer_context, '"');
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[309]++;
		for (uintptr_t i = 0; (i < value_length); i++)
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[310]++;
			char ch = value[i];
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[311]++;
			if ((ch == '"'))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[312]++;
				CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\\"", 2);
			}
			else
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[313]++;
				if ((ch == '\\'))
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[314]++;
					CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\\\", 2);
				}
				else
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[315]++;
					if ((ch == '\n'))
					{
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[316]++;
						CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\n", 2);
					}
					else
					{
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[317]++;
						if ((ch == '\r'))
						{
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[318]++;
							CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\r", 2);
						}
						else
						{
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[319]++;
							if ((ch == '\t'))
							{
								__camp_coverage_ext_json_touch();
								__camp_coverage_ext_json_counters[320]++;
								CharWriter_writeCharArray((CharWriter)writer, writer_context, "\\t", 2);
							}
							else
							{
								__camp_coverage_ext_json_touch();
								__camp_coverage_ext_json_counters[321]++;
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
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[322]++;
	CharWriter_writeChar((CharWriter)writer, writer_context, '"');
}

void writeJsonPreEscapedString(CharWriter writer, void *writer_context, const char *value, uintptr_t value_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[323]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[324]++;
	CharWriter_writeChar((CharWriter)writer, writer_context, '"');
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[325]++;
	CharWriter_writeCharArray((CharWriter)writer, writer_context, value, value_length);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[326]++;
	CharWriter_writeChar((CharWriter)writer, writer_context, '"');
}

uintptr_t unescapedFormatCore(const char *value, uintptr_t value_length, char *buffer, uintptr_t buffer_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[327]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[328]++;
	uintptr_t required = (unescapedLength(value, value_length) + 1);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[329]++;
	if ((buffer_length < required))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[330]++;
		return required;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[331]++;
	uintptr_t written = 0;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[332]++;
	bool isEscaped = false;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[333]++;
		for (uintptr_t i = 0; (i < value_length); i++)
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[334]++;
			char ch = value[i];
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[335]++;
			if (isEscaped)
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[336]++;
				buffer[written] = unescapeChar(ch);
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[337]++;
				written++;
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[338]++;
				isEscaped = false;
				goto __for_continue36;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[339]++;
			if ((ch == '\\'))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[340]++;
				isEscaped = true;
				goto __for_continue36;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[341]++;
			buffer[written] = ch;
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[342]++;
			written++;
__for_continue36: ;
		}
__for_break37: ;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[343]++;
	buffer[written] = '\0';
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[344]++;
	return required;
}

uintptr_t unescapedLength(const char *value, uintptr_t value_length)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[345]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[346]++;
	uintptr_t length = 0;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[347]++;
	bool isEscaped = false;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[348]++;
		for (uintptr_t i = 0; (i < value_length); i++)
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[349]++;
			char ch = value[i];
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[350]++;
			if (isEscaped)
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[351]++;
				length++;
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[352]++;
				isEscaped = false;
				goto __for_continue38;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[353]++;
			if ((ch == '\\'))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[354]++;
				isEscaped = true;
				goto __for_continue38;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[355]++;
			length++;
__for_continue38: ;
		}
__for_break39: ;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[356]++;
	return length;
}

char unescapeChar(char ch)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[357]++;
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[358]++;
	if ((ch == 'n'))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[359]++;
		return '\n';
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[360]++;
	if ((ch == 'r'))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[361]++;
		return '\r';
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[362]++;
	if ((ch == 't'))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[363]++;
		return '\t';
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[364]++;
	if ((ch == 'b'))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[365]++;
		return '\b';
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[366]++;
	if ((ch == 'f'))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[367]++;
		return '\f';
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[368]++;
	return ch;
}

bool elementsIter_next(elementsIter *this, JsonView *current)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[35]++;
	if ((this->__state == -1))
	{
		return false;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[35]++;
	if ((this->__state == 1))
	{
		goto __iter_resume1;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[35]++;
	if ((this->__state == 2))
	{
		goto __iter_resume2;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[369]++;
	if ((JsonView_getType(&this->__iter_this) != JsonType_ARRAY))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[370]++;
		this->__state = -1;
		return false;
	}
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[371]++;
		this->value = JsonView_span(&this->__iter_this, &this->value_length);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[372]++;
	if ((this->value_length < 2))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[373]++;
		this->__state = -1;
		return false;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[374]++;
	this->index = 1;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[375]++;
		while (true)
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[376]++;
			this->i = skipWhitespace(this->value, this->value_length, this->index);
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[377]++;
			if (((this->i >= this->value_length) || (this->value[this->i] == ']')))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[378]++;
				this->__state = -1;
				return false;
			}
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[379]++;
				this->itemRange = &this->value[this->i];
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[379]++;
				this->itemRange_length = (this->value_length - this->i);
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[380]++;
			this->result = scanView(this->itemRange, this->itemRange_length);
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[381]++;
			*current = (JsonView){ .range = this->itemRange, .range_length = this->itemRange_length };
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[381]++;
			this->__state = 1;
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[381]++;
			return true;
__iter_resume1: ;
			;
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[382]++;
			if (((this->result.type == JsonType_ERROR) || (this->result.consumed == 0)))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[383]++;
				this->__state = -1;
				return false;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[384]++;
			this->nextIndex = skipWhitespace(this->value, this->value_length, (this->i + this->result.consumed));
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[385]++;
			if (((this->nextIndex < this->value_length) && (this->value[this->nextIndex] == ',')))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[386]++;
				this->index = (this->nextIndex + 1);
			}
			else
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[387]++;
				if (((this->nextIndex < this->value_length) && (this->value[this->nextIndex] == ']')))
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[388]++;
					this->__state = -1;
					return false;
				}
				else
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[389]++;
					if ((this->nextIndex < this->value_length))
					{
						{
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[390]++;
							this->errorRange = &this->value[this->nextIndex];
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[390]++;
							this->errorRange_length = (this->value_length - this->nextIndex);
						}
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[391]++;
						if ((scanView(this->errorRange, this->errorRange_length).type == JsonType_ERROR))
						{
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[392]++;
							*current = (JsonView){ .range = this->errorRange, .range_length = this->errorRange_length };
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[392]++;
							this->__state = 2;
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[392]++;
							return true;
__iter_resume2: ;
							;
						}
					}
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[393]++;
					this->__state = -1;
					return false;
				}
			}
__while_continue178: ;
		}
__while_break179: ;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[35]++;
	this->__state = -1;
	return false;
}

void elementsIter_destroy(elementsIter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[35]++;
	if ((this->__state != -1))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[35]++;
		this->__state = -1;
	}
}

bool elementsIter_iter(void *ctx, JsonView *current)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[35]++;
	elementsIter *state = (elementsIter *)(ctx);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[35]++;
	if ((current == NULL))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[35]++;
		elementsIter_destroy(state);
		return false;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[35]++;
	return elementsIter_next(state, current);
}

bool propertiesIter_next(propertiesIter *this, JsonProperty *current)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[37]++;
	if ((this->__state == -1))
	{
		return false;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[37]++;
	if ((this->__state == 1))
	{
		goto __iter_resume1;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[37]++;
	if ((this->__state == 2))
	{
		goto __iter_resume2;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[394]++;
	if ((JsonView_getType(&this->__iter_this) != JsonType_OBJECT))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[395]++;
		this->__state = -1;
		return false;
	}
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[396]++;
		this->value = JsonView_span(&this->__iter_this, &this->value_length);
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[397]++;
	if ((this->value_length < 2))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[398]++;
		this->__state = -1;
		return false;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[399]++;
	this->index = 1;
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[400]++;
		while (true)
		{
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[401]++;
			this->i = skipWhitespace(this->value, this->value_length, this->index);
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[402]++;
			if (((this->i >= this->value_length) || (this->value[this->i] == '}')))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[403]++;
				this->__state = -1;
				return false;
			}
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[404]++;
				this->propertyRange = &this->value[this->i];
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[404]++;
				this->propertyRange_length = (this->value_length - this->i);
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[405]++;
			this->result = scanProperty(this->propertyRange, this->propertyRange_length);
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[406]++;
			*current = (JsonProperty){ .range = this->propertyRange, .range_length = this->propertyRange_length };
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[406]++;
			this->__state = 1;
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[406]++;
			return true;
__iter_resume1: ;
			;
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[407]++;
			if ((!this->result.valid || (this->result.consumed == 0)))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[408]++;
				this->__state = -1;
				return false;
			}
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[409]++;
			this->nextIndex = skipWhitespace(this->value, this->value_length, (this->i + this->result.consumed));
			__camp_coverage_ext_json_touch();
			__camp_coverage_ext_json_counters[410]++;
			if (((this->nextIndex < this->value_length) && (this->value[this->nextIndex] == ',')))
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[411]++;
				this->index = (this->nextIndex + 1);
			}
			else
			{
				__camp_coverage_ext_json_touch();
				__camp_coverage_ext_json_counters[412]++;
				if (((this->nextIndex < this->value_length) && (this->value[this->nextIndex] == '}')))
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[413]++;
					this->__state = -1;
					return false;
				}
				else
				{
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[414]++;
					if ((this->nextIndex < this->value_length))
					{
						{
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[415]++;
							this->errorRange = &this->value[this->nextIndex];
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[415]++;
							this->errorRange_length = (this->value_length - this->nextIndex);
						}
						__camp_coverage_ext_json_touch();
						__camp_coverage_ext_json_counters[416]++;
						if (!scanProperty(this->errorRange, this->errorRange_length).valid)
						{
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[417]++;
							*current = (JsonProperty){ .range = this->errorRange, .range_length = this->errorRange_length };
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[417]++;
							this->__state = 2;
							__camp_coverage_ext_json_touch();
							__camp_coverage_ext_json_counters[417]++;
							return true;
__iter_resume2: ;
							;
						}
					}
					__camp_coverage_ext_json_touch();
					__camp_coverage_ext_json_counters[418]++;
					this->__state = -1;
					return false;
				}
			}
__while_continue180: ;
		}
__while_break181: ;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[37]++;
	this->__state = -1;
	return false;
}

void propertiesIter_destroy(propertiesIter *this)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[37]++;
	if ((this->__state != -1))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[37]++;
		this->__state = -1;
	}
}

bool propertiesIter_iter(void *ctx, JsonProperty *current)
{
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[37]++;
	propertiesIter *state = (propertiesIter *)(ctx);
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[37]++;
	if ((current == NULL))
	{
		__camp_coverage_ext_json_touch();
		__camp_coverage_ext_json_counters[37]++;
		propertiesIter_destroy(state);
		return false;
	}
	__camp_coverage_ext_json_touch();
	__camp_coverage_ext_json_counters[37]++;
	return propertiesIter_next(state, current);
}

