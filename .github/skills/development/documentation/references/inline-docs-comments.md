# Inline Documentation & Comment Patterns

## Doc comments
Document public APIs, non-obvious behavior, business rules and workarounds (with an
issue link). Do not document obvious code or restate what it does.

```python
def calculate_shipping(weight_kg: float, destination: str) -> Decimal:
    """Calculate shipping cost in USD from weight and destination.

    Zone-based: base rate plus per-kg charge; international adds a customs fee.

    Args:
        weight_kg: Package weight in kilograms; must be positive.
        destination: ISO 3166-1 alpha-2 country code, e.g. "US".

    Returns:
        Shipping cost in USD.

    Raises:
        ValueError: If weight_kg <= 0.
        InvalidDestinationError: If the country is not supported.
    """
```

Use the language's native format (XML docs in C#, JSDoc/TSDoc, docstrings).

## Comments
Keep: why a choice was made, business rules with their source
(`# PROMO-2024-Q1: first-time customers within 30 days`), warnings
(`# WARNING: 100 req/min rate limit`), `TODO(#123): ...` with an issue, algorithm sources.

Delete: comments restating code, comments contradicting code, commented-out code,
banner/noise comments.
