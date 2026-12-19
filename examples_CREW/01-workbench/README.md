# Workbench examples

This is a public, optional example dataset outside the addon. It is intended
for manually exercising the Resource workbench and can be copied or omitted
when distributing the plugin.

1. Open the CREW workbench.
2. Choose `res://examples_CREW/01-workbench` as the Resource source folder.
3. Select `CREWExampleUpgrade` or `CREWExampleQuest` in the type list.
4. Select a row to inspect its values and metadata. The folder is one coherent
   showcase dataset, so both types and their relationships are available at
   once.
5. For the smallest relationship experiment, select the
   `relationship_enter_demo` row and move to either `Featured upgrade` or
   `Reward upgrade ID`.
6. Press Enter. The first opens the referenced nested Resource; the second
   resolves the scalar identity and opens the matching Upgrade Resource. The
   active spreadsheet remains on `CREWExampleQuest`.
7. Expand the typed `WHERE` editor and try conditions such as:
   - `Cost` greater than `100`
   - `Enabled` equals `true`
   - `Recommended level` greater than or equal to `4`
8. Use the source locator column to distinguish the `.tres` files. The two
   `lost_cart` quest files intentionally share one identity so the `Id` cells
   show the duplicate-policy warning.
9. The blank `Required authoring note` field intentionally demonstrates a
   required-null warning. Header policy details are available by hovering the
   column title.

The upgrade examples include a nested `CREWExampleModifier` Resource and an
external texture reference. The quest examples provide a second type, direct
and scalar relationships, a required-null value, a duplicate identity, and
multiple rows for paging and type navigation.
