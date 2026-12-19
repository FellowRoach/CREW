@abstract
class_name CREWQueryExpression
extends RefCounted
## Canonical base for values, references, predicates, and calculated expressions.
##
## Fluent methods create a new canonical node. Variant operands form the
## literal-coercion boundary: expressions remain expression operands, while
## other values become [CREWLiteralExpression] instances.

## Creates an equality comparison with a literal or expression operand.
func equals(value: Variant) -> CREWComparisonExpression:
	return _compare(CREWComparisonExpression.ComparisonOperator.EQUAL, value)


## Creates an inequality comparison with a literal or expression operand.
func not_equals(value: Variant) -> CREWComparisonExpression:
	return _compare(CREWComparisonExpression.ComparisonOperator.NOT_EQUAL, value)


## Creates a greater-than comparison with a literal or expression operand.
func greater_than(value: Variant) -> CREWComparisonExpression:
	return _compare(CREWComparisonExpression.ComparisonOperator.GREATER_THAN, value)


## Creates a less-than comparison with a literal or expression operand.
func less_than(value: Variant) -> CREWComparisonExpression:
	return _compare(CREWComparisonExpression.ComparisonOperator.LESS_THAN, value)


## Creates an inclusive greater-than comparison.
func greater_than_or_equal(value: Variant) -> CREWComparisonExpression:
	return _compare(
		CREWComparisonExpression.ComparisonOperator.GREATER_THAN_OR_EQUAL,
		value,
	)


## Creates an inclusive less-than comparison.
func less_than_or_equal(value: Variant) -> CREWComparisonExpression:
	return _compare(
		CREWComparisonExpression.ComparisonOperator.LESS_THAN_OR_EQUAL,
		value,
	)


## Creates an addition expression with a literal or expression operand.
func add(value: Variant) -> CREWArithmeticExpression:
	return _arithmetic(CREWArithmeticExpression.ArithmeticOperator.ADD, value)


## Creates a subtraction expression with a literal or expression operand.
func subtract(value: Variant) -> CREWArithmeticExpression:
	return _arithmetic(CREWArithmeticExpression.ArithmeticOperator.SUBTRACT, value)


## Creates a multiplication expression with a literal or expression operand.
func multiply(value: Variant) -> CREWArithmeticExpression:
	return _arithmetic(CREWArithmeticExpression.ArithmeticOperator.MULTIPLY, value)


## Creates a division expression with a literal or expression operand.
func divide(value: Variant) -> CREWArithmeticExpression:
	return _arithmetic(CREWArithmeticExpression.ArithmeticOperator.DIVIDE, value)


## Creates a modulo expression with a literal or expression operand.
func modulo(value: Variant) -> CREWArithmeticExpression:
	return _arithmetic(CREWArithmeticExpression.ArithmeticOperator.MODULO, value)


## Creates a logical conjunction with a literal or expression operand.
func and_(value: Variant) -> CREWLogicalExpression:
	return CREWLogicalExpression.new(
		self,
		CREWLogicalExpression.LogicalOperator.AND,
		_coerce_operand(value),
	)


## Creates a logical disjunction with a literal or expression operand.
func or_(value: Variant) -> CREWLogicalExpression:
	return CREWLogicalExpression.new(
		self,
		CREWLogicalExpression.LogicalOperator.OR,
		_coerce_operand(value),
	)


## Creates the logical inversion of this expression.
func not_() -> CREWLogicalExpression:
	return CREWLogicalExpression.new(
		self,
		CREWLogicalExpression.LogicalOperator.NOT,
	)


## Creates a null check for this expression.
func is_null() -> CREWNullCheckExpression:
	return CREWNullCheckExpression.new(
		self,
		CREWNullCheckExpression.NullCheckOperator.IS_NULL,
	)


## Creates a non-null check for this expression.
func is_not_null() -> CREWNullCheckExpression:
	return CREWNullCheckExpression.new(
		self,
		CREWNullCheckExpression.NullCheckOperator.IS_NOT_NULL,
	)


## Creates a case-insensitive string or collection containment expression.
func contains(value: Variant) -> CREWFunctionExpression:
	return CREWFunctionExpression.new(
		&"contains",
		[self, _coerce_operand(value)],
	)


## Creates a case-insensitive string prefix expression.
func starts_with(value: Variant) -> CREWFunctionExpression:
	return CREWFunctionExpression.new(
		&"starts_with",
		[self, _coerce_operand(value)],
	)


## Creates a case-insensitive string suffix expression.
func ends_with(value: Variant) -> CREWFunctionExpression:
	return CREWFunctionExpression.new(
		&"ends_with",
		[self, _coerce_operand(value)],
	)


@abstract
func accept(visitor: CREWExpressionVisitor) -> Variant


func _compare(operator: CREWComparisonExpression.ComparisonOperator, value: Variant) \
-> CREWComparisonExpression:
	return CREWComparisonExpression.new(self, operator, _coerce_operand(value))


func _arithmetic(operator: CREWArithmeticExpression.ArithmeticOperator, value: Variant) \
-> CREWArithmeticExpression:
	return CREWArithmeticExpression.new(self, operator, _coerce_operand(value))


func _coerce_operand(value: Variant) -> CREWQueryExpression:
	if value is CREWQueryExpression:
		return value
	return CREWLiteralExpression.new(value)
