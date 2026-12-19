class_name CREWResourceWhereValueFieldTest
extends GdUnitTestSuite

const VALUE_FIELD_SCENE := preload(
	"res://addons/crew/editor/pages/resources/where_filter/crew_resource_where_value_field.tscn"
)


func test_typed_controls_return_boolean_enum_and_empty_values() -> void:
	var field := VALUE_FIELD_SCENE.instantiate() as CREWResourceWhereValueField
	add_child(field)
	await get_tree().process_frame

	field.configure(TYPE_BOOL, true)
	var bool_result := field.get_value_result()
	assert_bool(bool_result.get("valid", false)).is_true()
	assert_bool(bool_result.get("value", false)).is_true()

	field.configure(TYPE_INT, 2, PROPERTY_HINT_ENUM, "Warrior,Mage:2")
	var int_enum_result := field.get_value_result()
	assert_bool(int_enum_result.get("valid", false)).is_true()
	assert_int(int_enum_result.get("value", -1)).is_equal(2)

	field.configure(TYPE_STRING, "Mage", PROPERTY_HINT_ENUM, "Warrior,Mage")
	var string_enum_result := field.get_value_result()
	assert_bool(string_enum_result.get("valid", false)).is_true()
	assert_str(String(string_enum_result.get("value", ""))).is_equal("Mage")

	field.configure(TYPE_ARRAY, ["one", "two"])
	var array_result := field.get_value_result(TYPE_ARRAY)
	assert_bool(array_result.get("valid", false)).is_true()
	var array_value: Variant = array_result.get("value", [])
	assert_bool(array_value is Array).is_true()
	assert_int((array_value as Array).size()).is_equal(2)

	field.free()
