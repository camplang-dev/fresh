#include "ext_json_private.h"

/* Private file declarations. */
void testScalarViews(Assertion **error);
void testNestedContainers(Assertion **error);
void testInvalidInputs(Assertion **error);
void testWriterCompactRoundTrip(Assertion **error);
void testWriterPrettyAndUnescape(Assertion **error);

void testScalarViews(Assertion **error)
{
	JsonView nullView = (JsonView){ .range = " \t\r\n null \n", .range_length = 11 };
	camp_assert((JsonView_getType(&nullView) == JsonType_NULL), "nullView.Type == JsonType.NULL", "src/ext_json_tests.camp", 7, error);
	if (((*error) != 0))
	{
		return;
	}
	const char *_elements40;
	uintptr_t _length41;
	_elements40 = JsonView_span(&nullView, &_length41);
	camp_assert((CharArray_compareTo(_elements40, _length41, "null", 4, false) == 0), "nullView.span().compareTo(\"null\") == 0", "src/ext_json_tests.camp", 8, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert(JsonView_isNull(&nullView), "nullView.isNull()", "src/ext_json_tests.camp", 9, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert(!JsonView_isTrue(&nullView), "!nullView.isTrue()", "src/ext_json_tests.camp", 10, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert(!JsonView_isFalse(&nullView), "!nullView.isFalse()", "src/ext_json_tests.camp", 11, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert(!JsonView_asBool(&nullView), "!nullView.asBool()", "src/ext_json_tests.camp", 12, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((JsonView_asInt(&nullView) == 0), "nullView.asInt() == 0", "src/ext_json_tests.camp", 13, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView trueView = (JsonView){ .range = " true ", .range_length = 6 };
	camp_assert((JsonView_getType(&trueView) == JsonType_BOOL), "trueView.Type == JsonType.BOOL", "src/ext_json_tests.camp", 16, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert(JsonView_isTrue(&trueView), "trueView.isTrue()", "src/ext_json_tests.camp", 17, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert(JsonView_asBool(&trueView), "trueView.asBool()", "src/ext_json_tests.camp", 18, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView falseView = (JsonView){ .range = " false ", .range_length = 7 };
	camp_assert((JsonView_getType(&falseView) == JsonType_BOOL), "falseView.Type == JsonType.BOOL", "src/ext_json_tests.camp", 21, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert(JsonView_isFalse(&falseView), "falseView.isFalse()", "src/ext_json_tests.camp", 22, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert(!JsonView_asBool(&falseView), "!falseView.asBool()", "src/ext_json_tests.camp", 23, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView intView = (JsonView){ .range = " 42 ", .range_length = 4 };
	camp_assert((JsonView_getType(&intView) == JsonType_NUMBER), "intView.Type == JsonType.NUMBER", "src/ext_json_tests.camp", 26, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((JsonView_asInt(&intView) == 42), "intView.asInt() == 42", "src/ext_json_tests.camp", 27, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((JsonView_asDouble(&intView) == 42.0), "intView.asDouble() == 42.0", "src/ext_json_tests.camp", 28, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView doubleView = (JsonView){ .range = " -12.5 ", .range_length = 7 };
	camp_assert((JsonView_getType(&doubleView) == JsonType_NUMBER), "doubleView.Type == JsonType.NUMBER", "src/ext_json_tests.camp", 31, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((JsonView_asDouble(&doubleView) == -12.5), "doubleView.asDouble() == -12.5", "src/ext_json_tests.camp", 32, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((JsonView_asInt(&doubleView) == 0), "doubleView.asInt() == 0", "src/ext_json_tests.camp", 33, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView stringView = (JsonView){ .range = " \"a\\nb\\t\\\\\\\"\" ", .range_length = 14 };
	camp_assert((JsonView_getType(&stringView) == JsonType_STRING), "stringView.Type == JsonType.STRING", "src/ext_json_tests.camp", 36, error);
	if (((*error) != 0))
	{
		return;
	}
	const char *_elements42;
	uintptr_t _length43;
	_elements42 = JsonView_asStringEscaped(&stringView, &_length43);
	camp_assert((CharArray_compareTo(_elements42, _length43, "a\\nb\\t\\\\\\\"", 10, false) == 0), "stringView.asStringEscaped().compareTo(\"a\\\\nb\\\\t\\\\\\\\\\\\\\\"\") == 0", "src/ext_json_tests.camp", 37, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((JsonView_asInt(&stringView) == 0), "stringView.asInt() == 0", "src/ext_json_tests.camp", 38, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView invalidView = (JsonView){ .range = " x ", .range_length = 3 };
	camp_assert((JsonView_getType(&invalidView) == JsonType_ERROR), "invalidView.Type == JsonType.ERROR", "src/ext_json_tests.camp", 41, error);
	if (((*error) != 0))
	{
		return;
	}
	const char *_elements44;
	uintptr_t _length45;
	_elements44 = JsonView_span(&invalidView, &_length45);
	camp_assert((_length45 == 0), "invalidView.span().length == 0", "src/ext_json_tests.camp", 42, error);
	if (((*error) != 0))
	{
		return;
	}
}

void testNestedContainers(Assertion **error)
{
	JsonView view = (JsonView){ .range = "[{ \"name\": \"x[y]\", \"meta\": { \"ok\": true, \"count\": 2 } }, { \"name\": \"z}\", \"items\": [1, 2, 3] }]", .range_length = 94 };
	camp_assert((JsonView_getType(&view) == JsonType_ARRAY), "view.Type == JsonType.ARRAY", "src/ext_json_tests.camp", 48, error);
	if (((*error) != 0))
	{
		return;
	}
	int32_t objectCount = 0;
	int32_t itemTotal = 0;
	int32_t metaCount = 0;
	int32_t trueCount = 0;
	int32_t nameCount = 0;
	{
		elementsIter _foreachIter46 = JsonView_elements(view);
		JsonView _foreachCurrent47 = (JsonView){0};
		while (elementsIter_next(&_foreachIter46, &_foreachCurrent47))
		{
			JsonView elem = _foreachCurrent47;
			{
				camp_assert((JsonView_getType(&elem) == JsonType_OBJECT), "elem.Type == JsonType.OBJECT", "src/ext_json_tests.camp", 58, error);
				if (((*error) != 0))
				{
					goto __cleanup50;
				}
				objectCount++;
				{
					propertiesIter _foreachIter51 = JsonView_properties(elem);
					JsonProperty _foreachCurrent52 = (JsonProperty){0};
					while (propertiesIter_next(&_foreachIter51, &_foreachCurrent52))
					{
						JsonProperty prop = _foreachCurrent52;
						{
							const char *_elements55;
							uintptr_t _length56;
							_elements55 = JsonProperty_getNameEscaped(&prop, &_length56);
							const char *_elements62;
							uintptr_t _length63;
							_elements62 = JsonProperty_getNameEscaped(&prop, &_length63);
							const char *_elements85;
							uintptr_t _length86;
							_elements85 = JsonProperty_getNameEscaped(&prop, &_length86);
							if ((CharArray_compareTo(_elements55, _length56, "name", 4, false) == 0))
							{
								JsonView _receiver57 = JsonProperty_getValue(&prop);
								camp_assert((JsonView_getType(&_receiver57) == JsonType_STRING), "prop.Value.Type == JsonType.STRING", "src/ext_json_tests.camp", 65, error);
								if (((*error) != 0))
								{
									goto __cleanup58;
								}
								const char *name;
								uintptr_t name_length;
								JsonView _receiver59 = JsonProperty_getValue(&prop);
								JsonView _receiver60 = JsonProperty_getValue(&prop);
								JsonView _receiver61 = JsonProperty_getValue(&prop);
								name = JsonView_asStringEscaped(&_receiver61, &name_length);
								camp_assert(((CharArray_compareTo(name, name_length, "x[y]", 4, false) == 0) || (CharArray_compareTo(name, name_length, "z}", 2, false) == 0)), "name.compareTo(\"x[y]\") == 0 || name.compareTo(\"z}\") == 0", "src/ext_json_tests.camp", 67, error);
								if (((*error) != 0))
								{
									goto __cleanup58;
								}
								nameCount++;
							}
							else
							{
								if ((CharArray_compareTo(_elements62, _length63, "meta", 4, false) == 0))
								{
									JsonView _receiver64 = JsonProperty_getValue(&prop);
									camp_assert((JsonView_getType(&_receiver64) == JsonType_OBJECT), "prop.Value.Type == JsonType.OBJECT", "src/ext_json_tests.camp", 72, error);
									if (((*error) != 0))
									{
										goto __cleanup58;
									}
									{
										propertiesIter _foreachIter65 = JsonView_properties(JsonProperty_getValue(&prop));
										JsonProperty _foreachCurrent66 = (JsonProperty){0};
										while (propertiesIter_next(&_foreachIter65, &_foreachCurrent66))
										{
											JsonProperty meta = _foreachCurrent66;
											{
												const char *_elements69;
												uintptr_t _length70;
												_elements69 = JsonProperty_getNameEscaped(&meta, &_length70);
												const char *_elements76;
												uintptr_t _length77;
												_elements76 = JsonProperty_getNameEscaped(&meta, &_length77);
												if ((CharArray_compareTo(_elements69, _length70, "ok", 2, false) == 0))
												{
													JsonView _receiver71 = JsonProperty_getValue(&meta);
													camp_assert((JsonView_getType(&_receiver71) == JsonType_BOOL), "meta.Value.Type == JsonType.BOOL", "src/ext_json_tests.camp", 77, error);
													if (((*error) != 0))
													{
														goto __cleanup72;
													}
													JsonView _receiver73 = JsonProperty_getValue(&meta);
													JsonView _receiver74 = JsonProperty_getValue(&meta);
													JsonView _receiver75 = JsonProperty_getValue(&meta);
													camp_assert(JsonView_asBool(&_receiver75), "meta.Value.asBool()", "src/ext_json_tests.camp", 78, error);
													if (((*error) != 0))
													{
														goto __cleanup72;
													}
													trueCount++;
												}
												else
												{
													if ((CharArray_compareTo(_elements76, _length77, "count", 5, false) == 0))
													{
														JsonView _receiver78 = JsonProperty_getValue(&meta);
														JsonView _receiver79 = JsonProperty_getValue(&meta);
														JsonView _receiver80 = JsonProperty_getValue(&meta);
														camp_assert((JsonView_asInt(&_receiver80) == 2), "meta.Value.asInt() == 2", "src/ext_json_tests.camp", 83, error);
														if (((*error) != 0))
														{
															goto __cleanup72;
														}
														JsonView _receiver81 = JsonProperty_getValue(&meta);
														JsonView _receiver82 = JsonProperty_getValue(&meta);
														JsonView _receiver83 = JsonProperty_getValue(&meta);
														metaCount += JsonView_asInt(&_receiver83);
													}
													else
													{
														camp_fail("Unknown meta property", "src/ext_json_tests.camp", 88, error);
														if (((*error) != 0))
														{
															goto __cleanup72;
														}
													}
												}
											}
__foreach_continue67: ;
										}
										propertiesIter_destroy(&_foreachIter65);
										goto __foreach_done84;
__cleanup72: ;
										propertiesIter_destroy(&_foreachIter65);
__foreach_break68: ;
__foreach_done84: ;
									}
								}
								else
								{
									if ((CharArray_compareTo(_elements85, _length86, "items", 5, false) == 0))
									{
										JsonView _receiver87 = JsonProperty_getValue(&prop);
										camp_assert((JsonView_getType(&_receiver87) == JsonType_ARRAY), "prop.Value.Type == JsonType.ARRAY", "src/ext_json_tests.camp", 94, error);
										if (((*error) != 0))
										{
											goto __cleanup58;
										}
										{
											elementsIter _foreachIter88 = JsonView_elements(JsonProperty_getValue(&prop));
											JsonView _foreachCurrent89 = (JsonView){0};
											while (elementsIter_next(&_foreachIter88, &_foreachCurrent89))
											{
												JsonView item = _foreachCurrent89;
												{
													camp_assert((JsonView_getType(&item) == JsonType_NUMBER), "item.Type == JsonType.NUMBER", "src/ext_json_tests.camp", 97, error);
													if (((*error) != 0))
													{
														goto __cleanup92;
													}
													itemTotal += JsonView_asInt(&item);
												}
__foreach_continue90: ;
											}
											elementsIter_destroy(&_foreachIter88);
											goto __foreach_done93;
__cleanup92: ;
											elementsIter_destroy(&_foreachIter88);
__foreach_break91: ;
__foreach_done93: ;
										}
									}
									else
									{
										camp_fail("Unknown property name", "src/ext_json_tests.camp", 103, error);
										if (((*error) != 0))
										{
											goto __cleanup58;
										}
									}
								}
							}
						}
__foreach_continue53: ;
					}
					propertiesIter_destroy(&_foreachIter51);
					goto __foreach_done94;
__cleanup58: ;
					propertiesIter_destroy(&_foreachIter51);
__foreach_break54: ;
__foreach_done94: ;
				}
			}
__foreach_continue48: ;
		}
		elementsIter_destroy(&_foreachIter46);
		goto __foreach_done95;
__cleanup50: ;
		elementsIter_destroy(&_foreachIter46);
__foreach_break49: ;
__foreach_done95: ;
	}
	camp_assert((objectCount == 2), "objectCount == 2", "src/ext_json_tests.camp", 108, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((itemTotal == 6), "itemTotal == 6", "src/ext_json_tests.camp", 109, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((metaCount == 2), "metaCount == 2", "src/ext_json_tests.camp", 110, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((trueCount == 1), "trueCount == 1", "src/ext_json_tests.camp", 111, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((nameCount == 2), "nameCount == 2", "src/ext_json_tests.camp", 112, error);
	if (((*error) != 0))
	{
		return;
	}
}

void testInvalidInputs(Assertion **error)
{
	JsonView emptyView = (JsonView){ .range = " \t\r\n ", .range_length = 5 };
	camp_assert((JsonView_getType(&emptyView) == JsonType_NONE), "emptyView.Type == JsonType.NONE", "src/ext_json_tests.camp", 118, error);
	if (((*error) != 0))
	{
		return;
	}
	const char *_elements96;
	uintptr_t _length97;
	_elements96 = JsonView_span(&emptyView, &_length97);
	camp_assert((_length97 == 0), "emptyView.span().length == 0", "src/ext_json_tests.camp", 119, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView badString = (JsonView){ .range = "\"unterminated", .range_length = 13 };
	camp_assert((JsonView_getType(&badString) == JsonType_ERROR), "badString.Type == JsonType.ERROR", "src/ext_json_tests.camp", 122, error);
	if (((*error) != 0))
	{
		return;
	}
	const char *_elements98;
	uintptr_t _length99;
	_elements98 = JsonView_span(&badString, &_length99);
	camp_assert((_length99 == 0), "badString.span().length == 0", "src/ext_json_tests.camp", 123, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView badArray = (JsonView){ .range = "[1, 2", .range_length = 5 };
	camp_assert((JsonView_getType(&badArray) == JsonType_ERROR), "badArray.Type == JsonType.ERROR", "src/ext_json_tests.camp", 126, error);
	if (((*error) != 0))
	{
		return;
	}
	const char *_elements100;
	uintptr_t _length101;
	_elements100 = JsonView_span(&badArray, &_length101);
	camp_assert((_length101 == 0), "badArray.span().length == 0", "src/ext_json_tests.camp", 127, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView badNumber = (JsonView){ .range = "--1", .range_length = 3 };
	camp_assert((JsonView_getType(&badNumber) == JsonType_ERROR), "badNumber.Type == JsonType.ERROR", "src/ext_json_tests.camp", 130, error);
	if (((*error) != 0))
	{
		return;
	}
	const char *_elements102;
	uintptr_t _length103;
	_elements102 = JsonView_span(&badNumber, &_length103);
	camp_assert((_length103 == 0), "badNumber.span().length == 0", "src/ext_json_tests.camp", 131, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView invalidArray = (JsonView){ .range = "[1, --2]", .range_length = 8 };
	camp_assert((JsonView_getType(&invalidArray) == JsonType_ARRAY), "invalidArray.Type == JsonType.ARRAY", "src/ext_json_tests.camp", 134, error);
	if (((*error) != 0))
	{
		return;
	}
	int32_t validItems = 0;
	int32_t errorItems = 0;
	{
		elementsIter _foreachIter104 = JsonView_elements(invalidArray);
		JsonView _foreachCurrent105 = (JsonView){0};
		while (elementsIter_next(&_foreachIter104, &_foreachCurrent105))
		{
			JsonView item = _foreachCurrent105;
			{
				if ((JsonView_getType(&item) == JsonType_NUMBER))
				{
					camp_assert((JsonView_asInt(&item) == 1), "item.asInt() == 1", "src/ext_json_tests.camp", 141, error);
					if (((*error) != 0))
					{
						goto __cleanup108;
					}
					validItems++;
				}
				else
				{
					if ((JsonView_getType(&item) == JsonType_ERROR))
					{
						errorItems++;
					}
					else
					{
						camp_fail("Unexpected invalid array item type", "src/ext_json_tests.camp", 150, error);
						if (((*error) != 0))
						{
							goto __cleanup108;
						}
					}
				}
			}
__foreach_continue106: ;
		}
		elementsIter_destroy(&_foreachIter104);
		goto __foreach_done109;
__cleanup108: ;
		elementsIter_destroy(&_foreachIter104);
__foreach_break107: ;
__foreach_done109: ;
	}
	camp_assert((validItems == 1), "validItems == 1", "src/ext_json_tests.camp", 153, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((errorItems == 1), "errorItems == 1", "src/ext_json_tests.camp", 154, error);
	if (((*error) != 0))
	{
		return;
	}
	JsonView invalidObject = (JsonView){ .range = "{ \"ok\": 1, \"bad\" 2 }", .range_length = 20 };
	camp_assert((JsonView_getType(&invalidObject) == JsonType_OBJECT), "invalidObject.Type == JsonType.OBJECT", "src/ext_json_tests.camp", 157, error);
	if (((*error) != 0))
	{
		return;
	}
	int32_t validProperties = 0;
	int32_t invalidProperties = 0;
	{
		propertiesIter _foreachIter110 = JsonView_properties(invalidObject);
		JsonProperty _foreachCurrent111 = (JsonProperty){0};
		while (propertiesIter_next(&_foreachIter110, &_foreachCurrent111))
		{
			JsonProperty prop = _foreachCurrent111;
			{
				const char *_elements114;
				uintptr_t _length115;
				_elements114 = JsonProperty_span(&prop, &_length115);
				if ((_length115 == 0))
				{
					const char *_elements116;
					uintptr_t _length117;
					_elements116 = JsonProperty_getNameEscaped(&prop, &_length117);
					camp_assert((_length117 == 0), "prop.NameEscaped.length == 0", "src/ext_json_tests.camp", 164, error);
					if (((*error) != 0))
					{
						goto __cleanup118;
					}
					invalidProperties++;
				}
				else
				{
					const char *_elements119;
					uintptr_t _length120;
					_elements119 = JsonProperty_getNameEscaped(&prop, &_length120);
					camp_assert((CharArray_compareTo(_elements119, _length120, "ok", 2, false) == 0), "prop.NameEscaped.compareTo(\"ok\") == 0", "src/ext_json_tests.camp", 169, error);
					if (((*error) != 0))
					{
						goto __cleanup118;
					}
					JsonView _receiver121 = JsonProperty_getValue(&prop);
					JsonView _receiver122 = JsonProperty_getValue(&prop);
					JsonView _receiver123 = JsonProperty_getValue(&prop);
					camp_assert((JsonView_asInt(&_receiver123) == 1), "prop.Value.asInt() == 1", "src/ext_json_tests.camp", 170, error);
					if (((*error) != 0))
					{
						goto __cleanup118;
					}
					validProperties++;
				}
			}
__foreach_continue112: ;
		}
		propertiesIter_destroy(&_foreachIter110);
		goto __foreach_done124;
__cleanup118: ;
		propertiesIter_destroy(&_foreachIter110);
__foreach_break113: ;
__foreach_done124: ;
	}
	camp_assert((validProperties == 1), "validProperties == 1", "src/ext_json_tests.camp", 174, error);
	if (((*error) != 0))
	{
		return;
	}
	camp_assert((invalidProperties == 1), "invalidProperties == 1", "src/ext_json_tests.camp", 175, error);
	if (((*error) != 0))
	{
		return;
	}
}

void testWriterCompactRoundTrip(Assertion **error)
{
	List *_finally125 = 0;
	bool _cleanupActive126 = false;
	char *_finally129 = 0;
	bool _cleanupActive130 = false;
	_finally125 = (List *)(List_create(sizeof(char), NULL));
	_cleanupActive126 = true;
	List *chars = _finally125;
	bool (* _call127)(void *arg0, uintptr_t *arg1, char *arg2, uintptr_t arg3);
	void *_context128;
	_call127 = List_getCharWriter(chars, &_context128);
	JsonWriter writer;
	JsonWriter_op_initnew(&writer, (CharWriter)_call127, _context128, JsonFormat_COMPACT);
	JsonWriter_writeObjectStart(&writer);
	JsonWriter_writeName(&writer, "null", 4);
	JsonWriter_writeNull(&writer);
	JsonWriter_writeName(&writer, "bool", 4);
	JsonWriter_writeBool(&writer, true);
	JsonWriter_writeName(&writer, "int", 3);
	JsonWriter_writeInt(&writer, 12);
	JsonWriter_writeName(&writer, "double", 6);
	JsonWriter_writeDouble(&writer, 3.5);
	JsonWriter_writeNameEscaped(&writer, "text", 4);
	JsonWriter_writeString(&writer, "plain");
	JsonWriter_writeName(&writer, "items", 5);
	JsonWriter_writeArrayStart(&writer);
	JsonWriter_writeInt(&writer, 1);
	JsonWriter_writeInt(&writer, 2);
	JsonWriter_writeArrayEnd(&writer);
	JsonWriter_writeObjectEnd(&writer);
	char *output;
	uintptr_t output_length;
	output = List_copyArray(chars, 0, (((List_getLength((const List *)(chars)) - 0) >= 0) ? ((List_getLength((const List *)(chars)) - 0) - 0) : 0), &output_length);
	_finally129 = output;
	_cleanupActive130 = true;
	_finally129;
	camp_assert((output_length > 0), "output.length > 0", "src/ext_json_tests.camp", 202, error);
	if (((*error) != 0))
	{
		goto __cleanup131;
	}
	camp_assert((output[0] == '{'), "output[0] == '{'", "src/ext_json_tests.camp", 203, error);
	if (((*error) != 0))
	{
		goto __cleanup131;
	}
	JsonView view = (JsonView){ .range = output, .range_length = output_length };
	camp_assert((JsonView_getType(&view) == JsonType_OBJECT), "view.Type == JsonType.OBJECT", "src/ext_json_tests.camp", 206, error);
	if (((*error) != 0))
	{
		goto __cleanup131;
	}
	int32_t propertyCount = 0;
	int32_t itemTotal = 0;
	{
		propertiesIter _foreachIter132 = JsonView_properties(view);
		JsonProperty _foreachCurrent133 = (JsonProperty){0};
		while (propertiesIter_next(&_foreachIter132, &_foreachCurrent133))
		{
			JsonProperty prop = _foreachCurrent133;
			{
				const char *_elements136;
				uintptr_t _length137;
				_elements136 = JsonProperty_getNameEscaped(&prop, &_length137);
				const char *_elements142;
				uintptr_t _length143;
				_elements142 = JsonProperty_getNameEscaped(&prop, &_length143);
				const char *_elements147;
				uintptr_t _length148;
				_elements147 = JsonProperty_getNameEscaped(&prop, &_length148);
				const char *_elements152;
				uintptr_t _length153;
				_elements152 = JsonProperty_getNameEscaped(&prop, &_length153);
				const char *_elements157;
				uintptr_t _length158;
				_elements157 = JsonProperty_getNameEscaped(&prop, &_length158);
				const char *_elements164;
				uintptr_t _length165;
				_elements164 = JsonProperty_getNameEscaped(&prop, &_length165);
				if ((CharArray_compareTo(_elements136, _length137, "null", 4, false) == 0))
				{
					JsonView _receiver138 = JsonProperty_getValue(&prop);
					JsonView _receiver139 = JsonProperty_getValue(&prop);
					JsonView _receiver140 = JsonProperty_getValue(&prop);
					camp_assert(JsonView_isNull(&_receiver140), "prop.Value.isNull()", "src/ext_json_tests.camp", 214, error);
					if (((*error) != 0))
					{
						goto __cleanup141;
					}
					propertyCount++;
				}
				else
				{
					if ((CharArray_compareTo(_elements142, _length143, "bool", 4, false) == 0))
					{
						JsonView _receiver144 = JsonProperty_getValue(&prop);
						JsonView _receiver145 = JsonProperty_getValue(&prop);
						JsonView _receiver146 = JsonProperty_getValue(&prop);
						camp_assert(JsonView_asBool(&_receiver146), "prop.Value.asBool()", "src/ext_json_tests.camp", 219, error);
						if (((*error) != 0))
						{
							goto __cleanup141;
						}
						propertyCount++;
					}
					else
					{
						if ((CharArray_compareTo(_elements147, _length148, "int", 3, false) == 0))
						{
							JsonView _receiver149 = JsonProperty_getValue(&prop);
							JsonView _receiver150 = JsonProperty_getValue(&prop);
							JsonView _receiver151 = JsonProperty_getValue(&prop);
							camp_assert((JsonView_asInt(&_receiver151) == 12), "prop.Value.asInt() == 12", "src/ext_json_tests.camp", 224, error);
							if (((*error) != 0))
							{
								goto __cleanup141;
							}
							propertyCount++;
						}
						else
						{
							if ((CharArray_compareTo(_elements152, _length153, "double", 6, false) == 0))
							{
								JsonView _receiver154 = JsonProperty_getValue(&prop);
								JsonView _receiver155 = JsonProperty_getValue(&prop);
								JsonView _receiver156 = JsonProperty_getValue(&prop);
								camp_assert((JsonView_asDouble(&_receiver156) == 3.5), "prop.Value.asDouble() == 3.5", "src/ext_json_tests.camp", 229, error);
								if (((*error) != 0))
								{
									goto __cleanup141;
								}
								propertyCount++;
							}
							else
							{
								if ((CharArray_compareTo(_elements157, _length158, "text", 4, false) == 0))
								{
									JsonView _receiver159 = JsonProperty_getValue(&prop);
									JsonView _receiver160 = JsonProperty_getValue(&prop);
									JsonView _receiver161 = JsonProperty_getValue(&prop);
									const char *_elements162;
									uintptr_t _length163;
									_elements162 = JsonView_asStringEscaped(&_receiver161, &_length163);
									camp_assert((CharArray_compareTo(_elements162, _length163, "plain", 5, false) == 0), "prop.Value.asStringEscaped().compareTo(\"plain\") == 0", "src/ext_json_tests.camp", 234, error);
									if (((*error) != 0))
									{
										goto __cleanup141;
									}
									propertyCount++;
								}
								else
								{
									if ((CharArray_compareTo(_elements164, _length165, "items", 5, false) == 0))
									{
										{
											elementsIter _foreachIter166 = JsonView_elements(JsonProperty_getValue(&prop));
											JsonView _foreachCurrent167 = (JsonView){0};
											while (elementsIter_next(&_foreachIter166, &_foreachCurrent167))
											{
												JsonView item = _foreachCurrent167;
												itemTotal += JsonView_asInt(&item);
__foreach_continue168: ;
											}
											elementsIter_destroy(&_foreachIter166);
__foreach_break169: ;
										}
										propertyCount++;
									}
									else
									{
										camp_fail("Unknown compact writer property", "src/ext_json_tests.camp", 245, error);
										if (((*error) != 0))
										{
											goto __cleanup141;
										}
									}
								}
							}
						}
					}
				}
			}
__foreach_continue134: ;
		}
		propertiesIter_destroy(&_foreachIter132);
		goto __foreach_done170;
__cleanup141: ;
		propertiesIter_destroy(&_foreachIter132);
__foreach_break135: ;
__foreach_done170: ;
	}
	camp_assert((propertyCount == 6), "propertyCount == 6", "src/ext_json_tests.camp", 249, error);
	if (((*error) != 0))
	{
		goto __cleanup131;
	}
	camp_assert((itemTotal == 3), "itemTotal == 3", "src/ext_json_tests.camp", 250, error);
	if (((*error) != 0))
	{
		goto __cleanup131;
	}
__cleanup131: ;
	if (_cleanupActive130)
	{
		free((void *)(_finally129));
		_cleanupActive130 = false;
	}
	if (_cleanupActive126)
	{
		List_destroy(_finally125);
		_cleanupActive126 = false;
	}
}

void testWriterPrettyAndUnescape(Assertion **error)
{
	List *_finally171 = 0;
	bool _cleanupActive172 = false;
	char *_finally175 = 0;
	bool _cleanupActive176 = false;
	JsonView source = (JsonView){ .range = "{ \"line\": \"a\\nb\", \"nested\": [1, true] }", .range_length = 39 };
	_finally171 = (List *)(List_create(sizeof(char), NULL));
	_cleanupActive172 = true;
	List *chars = _finally171;
	bool (* _call173)(void *arg0, uintptr_t *arg1, char *arg2, uintptr_t arg3);
	void *_context174;
	_call173 = List_getCharWriter(chars, &_context174);
	JsonWriter writer;
	JsonWriter_op_initnew(&writer, (CharWriter)_call173, _context174, (JsonFormat_SPACES_2 | JsonFormat_CRLF));
	JsonWriter_writeJsonView(&writer, source);
	char *output;
	uintptr_t output_length;
	output = List_copyArray(chars, 0, (((List_getLength((const List *)(chars)) - 0) >= 0) ? ((List_getLength((const List *)(chars)) - 0) - 0) : 0), &output_length);
	_finally175 = output;
	_cleanupActive176 = true;
	_finally175;
	camp_assert((CharArray_compareTo(output, output_length, "{\r\n  \"line\": \"a\\nb\",\r\n  \"nested\": [\r\n    1,\r\n    true\r\n  ]\r\n}", 61, false) == 0), "output.compareTo(\"{\\r\\n  \\\"line\\\": \\\"a\\\\nb\\\",\\r\\n  \\\"nested\\\": [\\r\\n    1,\\r\\n    true\\r\\n  ]\\r\\n}\") == 0", "src/ext_json_tests.camp", 261, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	const char *escapedText = "a\\nb\\t\\\\\\\"\\r";
	uintptr_t escapedText_length = 12;
	uintptr_t required = CharArray_unescapedFormat(escapedText, escapedText_length, 0, 0);
	camp_assert((required == 8), "required == 8", "src/ext_json_tests.camp", 265, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	char *smallBuffer = (char *)(_alloca((sizeof(char) * 2)));
	uintptr_t smallBuffer_length = 2;
	camp_assert((CharArray_unescapedFormat(escapedText, escapedText_length, smallBuffer, smallBuffer_length) == required), "escapedText.unescapedFormat(smallBuffer) == required", "src/ext_json_tests.camp", 268, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	char *decoded = (char *)(_alloca((sizeof(char) * required)));
	uintptr_t decoded_length = required;
	camp_assert((CharArray_unescapedFormat(escapedText, escapedText_length, decoded, decoded_length) == required), "escapedText.unescapedFormat(decoded) == required", "src/ext_json_tests.camp", 271, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	camp_assert((decoded[0] == 'a'), "decoded[0] == 'a'", "src/ext_json_tests.camp", 272, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	camp_assert((decoded[1] == '\n'), "decoded[1] == '\\n'", "src/ext_json_tests.camp", 273, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	camp_assert((decoded[2] == 'b'), "decoded[2] == 'b'", "src/ext_json_tests.camp", 274, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	camp_assert((decoded[3] == '\t'), "decoded[3] == '\\t'", "src/ext_json_tests.camp", 275, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	camp_assert((decoded[4] == '\\'), "decoded[4] == '\\\\'", "src/ext_json_tests.camp", 276, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	camp_assert((decoded[5] == '"'), "decoded[5] == '\"'", "src/ext_json_tests.camp", 277, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	camp_assert((decoded[6] == '\r'), "decoded[6] == '\\r'", "src/ext_json_tests.camp", 278, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
	camp_assert((decoded[7] == '\0'), "decoded[7] == '\\0'", "src/ext_json_tests.camp", 279, error);
	if (((*error) != 0))
	{
		goto __cleanup177;
	}
__cleanup177: ;
	if (_cleanupActive176)
	{
		free((void *)(_finally175));
		_cleanupActive176 = false;
	}
	if (_cleanupActive172)
	{
		List_destroy(_finally171);
		_cleanupActive172 = false;
	}
}

