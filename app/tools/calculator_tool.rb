# frozen_string_literal: true

class CalculatorTool < ApplicationTool
  description "Evaluate a simple mathematical expression"

  param :expression, type: :string, desc: "Math expression, e.g. '15 * 4 + 2'"

  def execute(expression:)
    expr_str = expression.to_s.gsub(/\s+/, "")
    return error_result("Expression too long") if expr_str.length > 80
    return error_result("Invalid characters") unless expr_str.match?(/\A[0-9+\-*\/%().]+\z/)
    return error_result("Exponentiation is disallowed") if expr_str.include?("**")

    { expression: expression, result: ArithmeticParser.new(expr_str).parse }
  rescue StandardError => e
    error_result("Evaluation error: #{e.message}")
  end

  # Recursive-descent parser avoids Kernel.eval on user-provided expressions.
  class ArithmeticParser
    def initialize(input)
      @tokens = tokenize(input)
      @pos = 0
    end

    def parse
      value = parse_additive
      raise ArgumentError, "Unexpected token '#{peek}'" if peek

      value
    end

    private

    def tokenize(input)
      tokens = input.scan(/\d+(?:\.\d+)?|[+\-*\/%()]/)
      raise ArgumentError, "Invalid expression" unless tokens.join == input && !tokens.empty?

      tokens
    end

    def peek = @tokens[@pos]

    def consume
      tok = @tokens[@pos]
      @pos += 1
      tok
    end

    def parse_additive
      value = parse_multiplicative
      while peek == "+" || peek == "-"
        op = consume
        rhs = parse_multiplicative
        value = op == "+" ? value + rhs : value - rhs
      end
      value
    end

    def parse_multiplicative
      value = parse_unary
      while %w[* / %].include?(peek)
        op = consume
        rhs = parse_unary
        value = apply_mul_op(op, value, rhs)
      end
      value
    end

    def apply_mul_op(op, lhs, rhs)
      case op
      when "*" then lhs * rhs
      when "/" then lhs.is_a?(Integer) && rhs.is_a?(Integer) && rhs != 0 ? lhs / rhs : lhs.to_f / rhs
      when "%" then lhs % rhs
      end
    end

    def parse_unary
      if peek == "+" || peek == "-"
        op = consume
        val = parse_unary
        return op == "-" ? -val : val
      end
      parse_primary
    end

    def parse_primary
      if peek == "("
        consume
        value = parse_additive
        raise ArgumentError, "Missing closing parenthesis" unless consume == ")"

        return value
      end

      tok = consume
      raise ArgumentError, "Unexpected end of expression" unless tok&.match?(/\A\d+(?:\.\d+)?\z/)

      tok.include?(".") ? tok.to_f : tok.to_i
    end
  end
  private_constant :ArithmeticParser
end
