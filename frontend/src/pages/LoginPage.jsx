import { useEffect, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';

const REMEMBER_KEY = 'securebank.rememberedUsername';

function LoginPage() {
  const { login, loading } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();

  const [form, setForm] = useState({ username: '', password: '', rememberMe: false });
  const [error, setError] = useState('');

  const from = location.state?.from?.pathname || '/dashboard';

  useEffect(() => {
    const rememberedUsername = localStorage.getItem(REMEMBER_KEY);
    if (rememberedUsername) {
      setForm((prev) => ({ ...prev, username: rememberedUsername, rememberMe: true }));
    }
  }, []);

  const onSubmit = async (event) => {
    event.preventDefault();
    setError('');

    const result = await login(form.username, form.password);
    if (!result.ok) {
      setError(result.message);
      return;
    }

    if (form.rememberMe) {
      localStorage.setItem(REMEMBER_KEY, form.username.trim());
    } else {
      localStorage.removeItem(REMEMBER_KEY);
    }

    navigate(from, { replace: true });
  };

  return (
    <div className="login-page">
      <div className="login-card">
        <div className="login-badge">Secure Access</div>
        <h1>SecureBank Portal</h1>
        <p>Sign in to continue protected banking operations.</p>

        <div className="security-note">
          <strong>TLS-protected session</strong>
          <span>All credentials are encrypted during transmission.</span>
        </div>

        <form onSubmit={onSubmit} className="login-form">
          <label>
            Username
            <input
              type="text"
              value={form.username}
              onChange={(e) => setForm({ ...form, username: e.target.value })}
              required
              autoComplete="username"
            />
          </label>

          <label>
            Password
            <input
              type="password"
              value={form.password}
              onChange={(e) => setForm({ ...form, password: e.target.value })}
              required
              minLength={8}
              autoComplete="current-password"
            />
          </label>

          <div className="login-options">
            <label className="remember-me">
              <input
                type="checkbox"
                checked={form.rememberMe}
                onChange={(e) => setForm({ ...form, rememberMe: e.target.checked })}
              />
              <span>Remember me</span>
            </label>

            <a className="forgot-link" href="mailto:security@securebank.pk?subject=Password Reset Request">
              Forgot password?
            </a>
          </div>

          {error && <div className="error-box">{error}</div>}

          <button type="submit" disabled={loading}>
            {loading ? 'Signing in...' : 'Login'}
          </button>
        </form>
      </div>
    </div>
  );
}

export default LoginPage;
