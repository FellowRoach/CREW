@abstract
class_name CREWQuerySpec
extends RefCounted

enum Operation { SELECT, INSERT, UPDATE, DELETE }

var operation: Operation


@abstract
func accept(visitor: CREWQuerySpecVisitor) -> Variant
