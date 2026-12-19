class_name CREWPropertyMetadata
extends Resource
## Sparse, typed semantics for one reflected Resource property.
##
## Metadata supplements declarations. It never replaces a property's Variant
## type, default value, or nested Resource structure.

enum PatchPolicy {
	DEFAULT,
	PATCHABLE,
	REPLACE_ONLY,
	IMMUTABLE,
}

@export var is_identity: bool = false
@export var is_required: bool = false
@export var is_unique: bool = false
@export var is_localized: bool = false
@export var relationship_target: StringName = &""
@export var patch_policy: PatchPolicy = PatchPolicy.DEFAULT
@export var collection_item_property: StringName = &""
@export var validation_id: StringName = &""
@export var display_label: String = ""
@export var widget: StringName = &""


## Marks the property as the semantic identity and makes it required.
##
## Identity does not imply uniqueness; call [method unique] when the indexed
## identity value must be unique within a collection.
func identity() -> CREWPropertyMetadata:
	is_identity = true
	is_required = true
	return self


## Requires the property to contain a value.
func required() -> CREWPropertyMetadata:
	is_required = true
	return self


## Requires an indexed identity property to be unique within its collection.
##
## In the current source implementation, identity properties are the supported
## lookup index. Metadata validation reports non-identity usage explicitly.
func unique() -> CREWPropertyMetadata:
	is_unique = true
	return self


## Marks the property as a localization key resolved by the consuming project.
func localized() -> CREWPropertyMetadata:
	is_localized = true
	return self


## Declares the logical Resource type targeted by this relationship.
func relationship(target_type: StringName) -> CREWPropertyMetadata:
	relationship_target = target_type
	return self


## Allows the property to participate in explicit patch operations.
func patchable() -> CREWPropertyMetadata:
	patch_policy = PatchPolicy.PATCHABLE
	return self


## Allows replacement of the property while disallowing granular patching.
func replace_only() -> CREWPropertyMetadata:
	patch_policy = PatchPolicy.REPLACE_ONLY
	return self


## Prevents authoring services from changing the property.
func immutable() -> CREWPropertyMetadata:
	patch_policy = PatchPolicy.IMMUTABLE
	return self


## Declares the key used to identify an item inside an Array or Dictionary.
##
## This is a logical query key; it does not create a physical index or change
## the Resource's serialized structure.
func collection_item_key(key_property: StringName) -> CREWPropertyMetadata:
	collection_item_property = key_property
	return self


## Associates the property with a project-registered validation rule.
func validated_by(rule_id: StringName) -> CREWPropertyMetadata:
	validation_id = rule_id
	return self


## Sets the editor-facing label and optional widget identifier.
func shown_as(label: String, control: StringName = &"") -> CREWPropertyMetadata:
	display_label = label
	widget = control
	return self


## Returns whether this metadata object carries no semantic directives.
func is_empty() -> bool:
	return (
			not is_identity
			and not is_required
			and not is_unique
			and not is_localized
			and relationship_target == &""
			and patch_policy == PatchPolicy.DEFAULT
			and collection_item_property == &""
			and validation_id == &""
			and display_label.is_empty()
			and widget == &""
	)
