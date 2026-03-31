import { useEffect, useState } from 'react';
import apiClient from '../api/client';

function AdminPanelPage() {
  const [logs, setLogs] = useState([]);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const loadLogs = async () => {
      try {
        const response = await apiClient.get('/audit-logs?limit=100');
        setLogs(response.data.data || []);
      } catch (err) {
        setError(err.response?.data?.message || 'Failed to load audit logs');
      } finally {
        setLoading(false);
      }
    };

    loadLogs();
  }, []);

  return (
    <section className="page-stack">
      <div className="panel">
        <h3>Admin Panel</h3>
        <p>System oversight, audit events, and compliance trail.</p>
      </div>

      <div className="panel">
        <h3>Audit Events</h3>
        {loading ? <p>Loading logs...</p> : null}
        {error ? <div className="error-box">{error}</div> : null}

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Time</th>
                <th>Action</th>
                <th>Actor</th>
                <th>Entity</th>
                <th>Result</th>
                <th>IP</th>
              </tr>
            </thead>
            <tbody>
              {logs.map((log) => (
                <tr key={log.audit_id}>
                  <td>{new Date(log.created_at).toLocaleString()}</td>
                  <td>{log.action}</td>
                  <td>{log.actor_user_id ?? 'N/A'}</td>
                  <td>
                    {log.entity_name} ({log.entity_pk})
                  </td>
                  <td>{log.operation_result}</td>
                  <td>{log.ip_address || 'N/A'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </section>
  );
}

export default AdminPanelPage;
