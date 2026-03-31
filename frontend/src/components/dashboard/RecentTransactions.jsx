function formatDate(dateText) {
  if (!dateText) return 'N/A';
  return new Date(dateText).toLocaleString();
}

function RecentTransactions({ items }) {
  return (
    <section className="panel dashboard-panel">
      <div className="panel-title-row">
        <h3>Recent Transactions</h3>
      </div>

      {items.length === 0 ? (
        <p className="muted">No transaction activity found for your role.</p>
      ) : (
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Time</th>
                <th>Action</th>
                <th>Entity</th>
                <th>Status</th>
                <th>Actor</th>
              </tr>
            </thead>
            <tbody>
              {items.map((entry) => (
                <tr key={entry.audit_id}>
                  <td>{formatDate(entry.created_at)}</td>
                  <td>{entry.action}</td>
                  <td>{entry.entity_name || 'transactions'}</td>
                  <td>{entry.operation_result || 'success'}</td>
                  <td>{entry.actor_user_id ?? 'N/A'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
}

export default RecentTransactions;
