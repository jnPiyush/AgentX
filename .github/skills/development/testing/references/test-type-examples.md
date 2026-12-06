# Unit, Integration & E2E Testing Examples

## Unit (Arrange-Act-Assert with a mock)

```python
def test_get_user_valid_id_returns_user(mocker):
    db = mocker.Mock()
    db.find_by_id.return_value = User(id=123, name="Jane")
    service = UserService(db)

    user = service.get_user(123)

    assert user.name == "Jane"
    db.find_by_id.assert_called_once_with(123)
```

Use builders or factories for complex test data (`UserBuilder().with_id(123).build()`).

## Integration
- Database: Testcontainers (real engine, disposable) or a transaction rolled back per
  test; in-memory engines only when SQL dialect does not matter.
- API: drive the real app through a test client; assert status, body and side effects
  (e.g. `POST /users` -> 201, body has `id` and `email`).

## E2E (Playwright, TypeScript)

```typescript
test('user can complete checkout', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('button', { name: 'Add to cart' }).click();
  await page.goto('/checkout');
  await page.getByLabel('Email').fill('user@example.com');
  await page.getByRole('button', { name: 'Place order' }).click();
  await expect(page.getByTestId('order-number')).not.toBeEmpty();
});
```

Use unique test accounts and data per run; clean up afterwards.
