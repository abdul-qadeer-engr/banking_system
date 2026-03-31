import { useEffect, useState } from 'react';
import apiClient from '../api/client';

function FraudAlertsPage() {
  const [alerts, setAlerts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    const loadAlerts = async () => {
      try {
        const response = await apiClient.get('/fraud-alerts');
        setAlerts(response.data.data || []);
      } catch (err) {
        setError(err.response?.data?.message || 'Failed to fetch fraud alerts');
      } finally {
        setLoading(false);
      }
    };

    loadAlerts();
  }, []);

  return (
    <section className="panel">
      <h3>Fraud Alerts</h3>
      {loading ? <p>Loading alerts...</p> : null}
      {error ? <div className="error-box">{error}</div> : null}

      <div className="table-wrap">
        <table>
          <thead>
            <tr>
              <th>ID</th>
              <th>Transaction ID</th>
              <th>Severity</th>
              <th>Score</th>
              <th>Status</th>
              <th>Rule</th>
            </tr>
          </thead>
          <tbody>
            {alerts.map((alert) => (
              <tr key={alert.alert_id}>
                <td>{alert.alert_id}</td>
                <td>{alert.transaction_id}</td>
                <td>
                  <span className={`badge ${String(alert.severity).toLowerCase()}`}>{alert.severity}</span>
                </td>
                <td>{alert.score}</td>
                <td>{alert.status}</td>
                <td>{alert.triggered_by_rule}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </section>
  );
}

export default FraudAlertsPage;
