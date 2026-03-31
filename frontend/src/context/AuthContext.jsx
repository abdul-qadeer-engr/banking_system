import { createContext, useContext, useEffect, useMemo, useState } from 'react';
import apiClient from '../api/client';

const AuthContext = createContext(null);

export function AuthProvider({ children }) {
  const [token, setToken] = useState(localStorage.getItem('banking_token'));
  const [user, setUser] = useState(() => {
    const raw = localStorage.getItem('banking_user');
    return raw ? JSON.parse(raw) : null;
  });
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (token) {
      localStorage.setItem('banking_token', token);
    } else {
      localStorage.removeItem('banking_token');
    }
  }, [token]);

  useEffect(() => {
    if (user) {
      localStorage.setItem('banking_user', JSON.stringify(user));
    } else {
      localStorage.removeItem('banking_user');
    }
  }, [user]);

  const login = async (username, password) => {
    setLoading(true);
    try {
      const response = await apiClient.post('/auth/login', { username, password });
      setToken(response.data.token);
      setUser(response.data.user);
      return { ok: true };
    } catch (error) {
      const message = error.response?.data?.message || 'Login failed';
      return { ok: false, message };
    } finally {
      setLoading(false);
    }
  };

  const logout = async () => {
    try {
      if (token) {
        await apiClient.post('/auth/logout');
      }
    } catch (error) {
      // Ignore logout API failures and clear local session anyway.
    } finally {
      setToken(null);
      setUser(null);
    }
  };

  const value = useMemo(
    () => ({
      token,
      user,
      loading,
      isAuthenticated: Boolean(token && user),
      login,
      logout
    }),
    [token, user, loading]
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error('useAuth must be used inside AuthProvider');
  }
  return context;
}
