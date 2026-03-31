import { useEffect, useState } from 'react';
import apiClient from '../api/client';
import { useAuth } from '../context/AuthContext';

const initialForm = {
  customerId: '',
  accountType: 'savings',
  currencyCode: 'PKR',
  initialBalance: ''
};

function AccountsPage() {
  const { user } = useAuth();
  const [accounts, setAccounts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [form, setForm] = useState(initialForm);
  const [saving, setSaving] = useState(false);

  const canCreate = ['Owner', 'Manager', 'Staff'].includes(user.role);

  const fetchAccounts = async () => {
    try {
      setLoading(true);
      const response = await apiClient.get('/accounts');
      setAccounts(response.data.data || []);
      setError('');
    } catch (err) {
      setError(err.response?.data?.message || 'Failed to load accounts');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchAccounts();
  }, []);

  const createAccount = async (event) => {
    event.preventDefault();
    setSaving(true);

    try {
      await apiClient.post('/accounts', {
        customerId: Number(form.customerId),
        accountType: form.accountType,
        currencyCode: form.currencyCode,
        initialBalance: form.initialBalance === '' ? 0 : Number(form.initialBalance)
      });
      setForm(initialForm);
      await fetchAccounts();
    } catch (err) {
      setError(err.response?.data?.message || 'Failed to create account');
    } finally {
      setSaving(false);
    }
  };

  return (
    <section className="page-stack">
      <div className="panel">
        <h3>Accounts</h3>
        {loading ? <p>Loading accounts...</p> : null}
        {error ? <div className="error-box">{error}</div> : null}

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Account #</th>
                <th>Type</th>
                <th>Currency</th>
                <th>Balance</th>
                <th>Status</th>
              </tr>
            </thead>
            <tbody>
              {accounts.map((account) => (
                <tr key={account.account_id}>
                  <td>{account.account_number}</td>
                  <td>{account.account_type}</td>
                  <td>{account.currency_code}</td>
                  <td>{Number(account.balance).toLocaleString()}</td>
                  <td>{account.status}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {canCreate ? (
        <div className="panel">
          <h3>Create Account</h3>
          <form className="grid-form" onSubmit={createAccount}>
            <label>
              Customer ID
              <input
                type="number"
                value={form.customerId}
                onChange={(e) => setForm({ ...form, customerId: e.target.value })}
                required
              />
            </label>

            <label>
              Account Type
              <select
                value={form.accountType}
                onChange={(e) => setForm({ ...form, accountType: e.target.value })}
              >
                <option value="savings">Savings</option>
                <option value="current">Current</option>
                <option value="business">Business</option>
                <option value="loan">Loan</option>
              </select>
            </label>

            <label>
              Currency
              <input
                type="text"
                value={form.currencyCode}
                onChange={(e) => setForm({ ...form, currencyCode: e.target.value.toUpperCase() })}
                maxLength={3}
                required
              />
            </label>

            <label>
              Initial Balance
              <input
                type="number"
                min="0"
                step="0.01"
                value={form.initialBalance}
                onChange={(e) => setForm({ ...form, initialBalance: e.target.value })}
              />
            </label>

            <button type="submit" disabled={saving}>
              {saving ? 'Creating...' : 'Create Account'}
            </button>
          </form>
        </div>
      ) : null}
    </section>
  );
}

export default AccountsPage;
