# Backend Detailed Guide

This document explains how the Backend folder works, how requests are accepted or rejected, how SQL queries are executed, and how to troubleshoot connection issues.

## 1) Folder Structure

Backend/
- [.env](.env)
- [.env.example](.env.example)
- [server.js](server.js)
- [app.js](app.js)
- config/
  - [config/env.js](config/env.js)
  - [config/db.js](config/db.js)
- controllers/
  - [controllers/authController.js](controllers/authController.js)
  - [controllers/accountsController.js](controllers/accountsController.js)
  - [controllers/transactionsController.js](controllers/transactionsController.js)
  - [controllers/fraudAlertsController.js](controllers/fraudAlertsController.js)
  - [controllers/auditLogsController.js](controllers/auditLogsController.js)
- middlewares/
  - [middlewares/authenticate.js](middlewares/authenticate.js)
  - [middlewares/authorize.js](middlewares/authorize.js)
  - [middlewares/validate.js](middlewares/validate.js)
  - [middlewares/errorHandler.js](middlewares/errorHandler.js)
  - [middlewares/notFound.js](middlewares/notFound.js)
- routes/
  - [routes/index.js](routes/index.js)
  - [routes/authRoutes.js](routes/authRoutes.js)
  - [routes/accountsRoutes.js](routes/accountsRoutes.js)
  - [routes/transactionsRoutes.js](routes/transactionsRoutes.js)
  - [routes/fraudRoutes.js](routes/fraudRoutes.js)
  - [routes/auditRoutes.js](routes/auditRoutes.js)
- services/
  - [services/tokenService.js](services/tokenService.js)
- utils/
  - [utils/asyncHandler.js](utils/asyncHandler.js)
  - [utils/httpError.js](utils/httpError.js)

## 2) Startup Flow

1. [server.js](server.js) starts Express on the configured port.
2. [config/env.js](config/env.js) loads environment variables and validates required values.
3. [app.js](app.js) configures security and parsing middleware, mounts API routes at /api, then attaches not-found and error handlers.
4. [config/db.js](config/db.js) initializes PostgreSQL connection pool using DATABASE_URL.

## 3) Request Lifecycle (How Query Is Entertained or Rejected)

A typical request follows this path:

1. Route match in [routes/index.js](routes/index.js)
2. Input validation in [middlewares/validate.js](middlewares/validate.js)
3. Authentication in [middlewares/authenticate.js](middlewares/authenticate.js)
4. Authorization in [middlewares/authorize.js](middlewares/authorize.js)
5. Controller executes SQL through pool or transaction in controllers
6. Response returned or error passed to [middlewares/errorHandler.js](middlewares/errorHandler.js)

### Rejection Points

- 400 Bad Request:
  Input does not satisfy Zod schema in route-level validate middleware.
- 401 Unauthorized:
  Missing token, expired token, invalid token, or blacklisted token in authenticate middleware.
- 403 Forbidden:
  User role not allowed by authorize middleware.
- 404 Not Found:
  Route not registered, handled by [middlewares/notFound.js](middlewares/notFound.js).
- 500 Internal Server Error:
  Unhandled runtime/database errors, masked by error handler.

## 4) Route-by-Route Behavior

### Auth
Defined in [routes/authRoutes.js](routes/authRoutes.js)

- POST /api/auth/login
  - Validate username and password format.
  - Query users + roles in [controllers/authController.js](controllers/authController.js).
  - Compare bcrypt hash.
  - Log login attempt into login_attempts table.
  - Return JWT + user role data.
  - Rejects with 401 for wrong credentials.
  - Rejects with 403 for non-active users.

- POST /api/auth/logout
  - Requires valid token.
  - Blacklists token in [services/tokenService.js](services/tokenService.js).

### Accounts
Defined in [routes/accountsRoutes.js](routes/accountsRoutes.js)

- GET /api/accounts
  - Requires authentication.
  - Customers only see their own accounts.
  - Staff roles can view all accounts.

  - POST /api/accounts
  - Requires roles: ceo, Manager, Staff.
  - Validates customerId, accountType, currencyCode, etc.
  - Inserts account row in [controllers/accountsController.js](controllers/accountsController.js).

### Transactions
Defined in [routes/transactionsRoutes.js](routes/transactionsRoutes.js)

  - POST /api/transactions/deposit
  - Roles: ceo, Manager, Cashier.
  - Calls stored procedure sp_deposit.

  - POST /api/transactions/withdraw
  - Roles: ceo, Manager, Cashier.
  - Calls stored procedure sp_withdraw.

  - POST /api/transactions/transfer
  - Roles: ceo, Manager, Cashier, Customer.
  - Calls stored procedure sp_transfer.
  - Also sets app.txn_city and app.txn_country for fraud engine context when provided.

All transaction endpoints run inside BEGIN/COMMIT/ROLLBACK logic in [controllers/transactionsController.js](controllers/transactionsController.js), ensuring atomicity.

### Fraud Alerts
Defined in [routes/fraudRoutes.js](routes/fraudRoutes.js)

  - GET /api/fraud-alerts
  - Roles: ceo, Manager, Finance Director.
  - Returns latest alerts.

### Audit Logs
Defined in [routes/auditRoutes.js](routes/auditRoutes.js)

  - GET /api/audit-logs
  - Roles: ceo, Manager, Finance Director.
  - Returns latest audit events.

## 5) SQL and Database Dependencies

Your backend expects these database artifacts to exist:

- Tables: users, roles, accounts, customers, transactions, fraud_alerts, audit_logs, login_attempts
- Stored procedures: sp_deposit, sp_withdraw, sp_transfer
- Fraud trigger setup for transaction risk scoring (optional but integrated)
- Audit triggers (optional but integrated)

If procedures or tables are missing, transaction routes will reject with database errors (500).

## 6) Live DB Test Result (Executed)

A real DB query was executed via Backend environment credentials.
Result:
- Connection reached PostgreSQL but authentication failed.
- Error returned: password authentication failed for user postgres

This means:
- Host/port are reachable.
- Username/password combination in DATABASE_URL is incorrect for PostgreSQL, or password needs URL encoding.

## 7) Fix DATABASE_URL and Retest

Check [.env](.env):
- DATABASE_URL should be in this format:
  postgresql://username:password@host:port/database

If password contains special characters like @, :, /, #, ?, convert them to URL-encoded form.

Examples:
- @ becomes %40
- # becomes %23
- / becomes %2F

After updating .env:
1. Restart backend process.
2. Test health endpoint: GET /health
3. Test login endpoint with your seeded users.

## 8) How to Think About Accepted vs Rejected Queries

A query is accepted when all checks pass in this order:

1. Route exists
2. Input is valid
3. JWT is valid
4. Role is allowed
5. SQL executes successfully
6. Business constraints are satisfied (for example, non-negative balance in procedures)

A query is rejected if any one stage fails. This staged design prevents bad input, unauthorized access, and unsafe financial operations from reaching the database layer.

## 9) Recommended Next Improvements

- Replace in-memory token blacklist with Redis or DB table.
- Add request logging middleware with correlation IDs.
- Add rate limiter on auth and transaction endpoints.
- Standardize error payload shape for frontend clarity.
- Add automated integration tests for all routes.
