import { NavLink } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';

const navItems = [
  { to: '/dashboard', label: 'Dashboard' },
  { to: '/accounts', label: 'Accounts' },
  { to: '/transactions', label: 'Transactions' },
  { to: '/fraud-alerts', label: 'Fraud Alerts', roles: ['Owner', 'Manager', 'Finance Director'] },
  { to: '/admin', label: 'Admin Panel', roles: ['Owner', 'Manager'] }
];

function Layout({ children }) {
  const { user, logout } = useAuth();

  return (
    <div className="app-shell">
      <aside className="sidebar">
        <div className="brand">
          <h1>SecureBank</h1>
          <p>Digital Operations</p>
        </div>

        <nav className="nav-links">
          {navItems
            .filter((item) => !item.roles || item.roles.includes(user.role))
            .map((item) => (
              <NavLink
                key={item.to}
                to={item.to}
                className={({ isActive }) => (isActive ? 'nav-link active' : 'nav-link')}
              >
                {item.label}
              </NavLink>
            ))}
        </nav>

        <button className="logout-btn" onClick={logout}>
          Logout
        </button>
      </aside>

      <main className="main-content">
        <header className="topbar">
          <div>
            <h2>Welcome, {user.username}</h2>
            <p>{user.role}</p>
          </div>
        </header>
        {children}
      </main>
    </div>
  );
}

export default Layout;
