# React Frontend Component Breakdown

## Folder Structure

frontend/
- package.json
- index.html
- .env.example
- vite.config.js
- src/
  - main.jsx
  - App.jsx
  - styles.css
  - api/
    - client.js
  - context/
    - AuthContext.jsx
  - components/
    - Layout.jsx
    - ProtectedRoute.jsx
  - pages/
    - LoginPage.jsx
    - DashboardPage.jsx
    - AccountsPage.jsx
    - TransactionsPage.jsx
    - FraudAlertsPage.jsx
    - AdminPanelPage.jsx
    - NotFoundPage.jsx

## Component Responsibilities

- AuthContext.jsx
  - Stores JWT and authenticated user state.
  - Handles login and logout API calls.
  - Persists session state in local storage.

- ProtectedRoute.jsx
  - Blocks unauthenticated access.
  - Enforces role-based page access.

- Layout.jsx
  - Sidebar navigation and top header.
  - Role-aware navigation links.

- LoginPage.jsx
  - Login form with validation and error display.
  - Redirects to requested protected route after success.

- DashboardPage.jsx
  - Landing area with quick links to major modules.

- AccountsPage.jsx
  - List accounts.
  - Create account form for authorized roles.

- TransactionsPage.jsx
  - Deposit form.
  - Withdraw form.
  - Transfer form with location fields for fraud context.

- FraudAlertsPage.jsx
  - Lists fraud alerts and severity badges.

- AdminPanelPage.jsx
  - Compliance and operational audit log visibility.

- NotFoundPage.jsx
  - Fallback route for unmatched URLs.

## API Integration Summary

- Axios client in api/client.js
  - Base URL from VITE_API_BASE_URL.
  - Automatically attaches Bearer token.

- Connected backend endpoints
  - POST /auth/login
  - POST /auth/logout
  - GET /accounts
  - POST /accounts
  - POST /transactions/deposit
  - POST /transactions/withdraw
  - POST /transactions/transfer
  - GET /fraud-alerts
  - GET /audit-logs
