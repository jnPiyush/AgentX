# Common Design Patterns

Use a pattern only when a second implementation exists (YAGNI).

| Pattern | Use when | Shape |
|---------|----------|-------|
| Repository | Isolate data access from business logic | `IRepository<T>` with `GetByIdAsync`, `GetAllAsync`, `AddAsync` in Core; EF implementation in Infrastructure |
| Factory | Choose an implementation from runtime input | `IPaymentProcessor Create(string type)` |
| Strategy | Behavior varies by type (replaces if/else chains) | `IPricingStrategy.CalculatePrice(decimal)` per variant |

```csharp
public IPaymentProcessor Create(string type) => type switch
{
    "credit_card" => new CreditCardProcessor(),
    "paypal" => new PayPalProcessor(),
    _ => throw new ArgumentException($"Invalid payment type: {type}", nameof(type))
};
```
