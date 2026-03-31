import { useState } from 'react';
import apiClient from '../api/client';

function TransactionsPage() {
  const [depositForm, setDepositForm] = useState({ accountId: '', amount: '', description: '' });
  const [withdrawForm, setWithdrawForm] = useState({ accountId: '', amount: '', description: '' });
  const [transferForm, setTransferForm] = useState({
    fromAccountId: '',
    toAccountId: '',
    amount: '',
    description: '',
    txnCity: '',
    txnCountry: ''
  });
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  const clearFeedback = () => {
    setMessage('');
    setError('');
  };

  const submitDeposit = async (event) => {
    event.preventDefault();
    clearFeedback();

    try {
      await apiClient.post('/transactions/deposit', {
        accountId: Number(depositForm.accountId),
        amount: Number(depositForm.amount),
        description: depositForm.description || undefined
      });
      setMessage('Deposit completed successfully.');
      setDepositForm({ accountId: '', amount: '', description: '' });
    } catch (err) {
      setError(err.response?.data?.message || 'Deposit failed');
    }
  };

  const submitWithdraw = async (event) => {
    event.preventDefault();
    clearFeedback();

    try {
      await apiClient.post('/transactions/withdraw', {
        accountId: Number(withdrawForm.accountId),
        amount: Number(withdrawForm.amount),
        description: withdrawForm.description || undefined
      });
      setMessage('Withdrawal completed successfully.');
      setWithdrawForm({ accountId: '', amount: '', description: '' });
    } catch (err) {
      setError(err.response?.data?.message || 'Withdrawal failed');
    }
  };

  const submitTransfer = async (event) => {
    event.preventDefault();
    clearFeedback();

    try {
      await apiClient.post('/transactions/transfer', {
        fromAccountId: Number(transferForm.fromAccountId),
        toAccountId: Number(transferForm.toAccountId),
        amount: Number(transferForm.amount),
        description: transferForm.description || undefined,
        txnCity: transferForm.txnCity || undefined,
        txnCountry: transferForm.txnCountry || undefined
      });
      setMessage('Transfer completed successfully.');
      setTransferForm({
        fromAccountId: '',
        toAccountId: '',
        amount: '',
        description: '',
        txnCity: '',
        txnCountry: ''
      });
    } catch (err) {
      setError(err.response?.data?.message || 'Transfer failed');
    }
  };

  return (
    <section className="page-stack">
      {message ? <div className="success-box">{message}</div> : null}
      {error ? <div className="error-box">{error}</div> : null}

      <div className="panel">
        <h3>Deposit</h3>
        <form className="grid-form" onSubmit={submitDeposit}>
          <label>
            Account ID
            <input
              type="number"
              value={depositForm.accountId}
              onChange={(e) => setDepositForm({ ...depositForm, accountId: e.target.value })}
              required
            />
          </label>
          <label>
            Amount
            <input
              type="number"
              step="0.01"
              min="0.01"
              value={depositForm.amount}
              onChange={(e) => setDepositForm({ ...depositForm, amount: e.target.value })}
              required
            />
          </label>
          <label>
            Description
            <input
              type="text"
              value={depositForm.description}
              onChange={(e) => setDepositForm({ ...depositForm, description: e.target.value })}
            />
          </label>
          <button type="submit">Submit Deposit</button>
        </form>
      </div>

      <div className="panel">
        <h3>Withdraw</h3>
        <form className="grid-form" onSubmit={submitWithdraw}>
          <label>
            Account ID
            <input
              type="number"
              value={withdrawForm.accountId}
              onChange={(e) => setWithdrawForm({ ...withdrawForm, accountId: e.target.value })}
              required
            />
          </label>
          <label>
            Amount
            <input
              type="number"
              step="0.01"
              min="0.01"
              value={withdrawForm.amount}
              onChange={(e) => setWithdrawForm({ ...withdrawForm, amount: e.target.value })}
              required
            />
          </label>
          <label>
            Description
            <input
              type="text"
              value={withdrawForm.description}
              onChange={(e) => setWithdrawForm({ ...withdrawForm, description: e.target.value })}
            />
          </label>
          <button type="submit">Submit Withdrawal</button>
        </form>
      </div>

      <div className="panel">
        <h3>Transfer</h3>
        <form className="grid-form" onSubmit={submitTransfer}>
          <label>
            From Account ID
            <input
              type="number"
              value={transferForm.fromAccountId}
              onChange={(e) => setTransferForm({ ...transferForm, fromAccountId: e.target.value })}
              required
            />
          </label>
          <label>
            To Account ID
            <input
              type="number"
              value={transferForm.toAccountId}
              onChange={(e) => setTransferForm({ ...transferForm, toAccountId: e.target.value })}
              required
            />
          </label>
          <label>
            Amount
            <input
              type="number"
              step="0.01"
              min="0.01"
              value={transferForm.amount}
              onChange={(e) => setTransferForm({ ...transferForm, amount: e.target.value })}
              required
            />
          </label>
          <label>
            City
            <input
              type="text"
              value={transferForm.txnCity}
              onChange={(e) => setTransferForm({ ...transferForm, txnCity: e.target.value })}
            />
          </label>
          <label>
            Country
            <input
              type="text"
              value={transferForm.txnCountry}
              onChange={(e) => setTransferForm({ ...transferForm, txnCountry: e.target.value })}
            />
          </label>
          <label>
            Description
            <input
              type="text"
              value={transferForm.description}
              onChange={(e) => setTransferForm({ ...transferForm, description: e.target.value })}
            />
          </label>
          <button type="submit">Submit Transfer</button>
        </form>
      </div>
    </section>
  );
}

export default TransactionsPage;
