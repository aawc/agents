# When to Mock

Mock at **system boundaries** only:

- External APIs (payment, email, etc.)
- Databases (sometimes - prefer test DB)
- Time/randomness
- File system (sometimes)

Don't mock:

- Your own classes/modules
- Internal collaborators
- Anything you control

## Sourcing Mock Behavior

A boundary mock must return, raise, and write what the real dependency
actually would — otherwise the suite goes green against behavior that
doesn't exist (mock drift). Take mock behavior from an independent
source, never from what your code currently sends:

- A recorded response from the real dependency (saved payload, log
  capture, VCR-style cassette)
- The provider's docs, types, or schema
- A contract test that exercises the real dependency

When the real dependency changes, re-record and update the mock —
don't hand-edit it to match what your code now sends.

## Designing for Mockability

At system boundaries, design interfaces that are easy to mock:

**1. Use dependency injection**

Pass external dependencies in rather than creating them internally:

```typescript
// Easy to mock
function processPayment(order, paymentClient) {
  return paymentClient.charge(order.total);
}

// Hard to mock
function processPayment(order) {
  const client = new StripeClient(process.env.STRIPE_KEY);
  return client.charge(order.total);
}
```

**2. Prefer SDK-style interfaces over generic fetchers**

Create specific functions for each external operation instead of one generic function with conditional logic:

```typescript
// GOOD: Each function is independently mockable
const api = {
  getUser: (id) => fetch(`/users/${id}`),
  getOrders: (userId) => fetch(`/users/${userId}/orders`),
  createOrder: (data) => fetch('/orders', { method: 'POST', body: data }),
};

// BAD: Mocking requires conditional logic inside the mock
const api = {
  fetch: (endpoint, options) => fetch(endpoint, options),
};
```

The SDK approach means:
- Each mock returns one specific shape
- No conditional logic in test setup
- Easier to see which endpoints a test exercises
- Type safety per endpoint

## Verify Effects, Not Interactions

Prefer asserting what your code does with the boundary's result — state
observable through the seam — over how many times the boundary was
called or in what order:

```typescript
// BAD: call-count interaction testing
expect(mockPayment.process).toHaveBeenCalledTimes(1);

// GOOD: the effect is observable state
expect(order.status).toBe("paid");

// Legitimate when the boundary has no observable state (an email
// sender, a payment gateway): assert the content of the request
// you sent — still not the call count or order
expect(mockPayment.process).toHaveBeenCalledWith(4200);
```

