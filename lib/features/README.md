# Features (presentation)

One folder per user-facing feature, each with a `presentation/` folder and,
when it earns one, `application/` for Riverpod providers and controllers.

The feature layer may depend on core, domain, and data — never on another
feature's internals. Shared widgets belong in `lib/core/widgets`.
