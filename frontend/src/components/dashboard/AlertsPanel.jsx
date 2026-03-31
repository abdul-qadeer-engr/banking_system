function AlertsPanel({ alerts }) {
  return (
    <section className="panel dashboard-panel">
      <div className="panel-title-row">
        <h3>Alerts</h3>
      </div>

      {alerts.length === 0 ? (
        <p className="muted">No active alerts available.</p>
      ) : (
        <ul className="alerts-list">
          {alerts.map((alert) => (
            <li key={alert.alert_id} className="alert-item">
              <div>
                <strong>Txn #{alert.transaction_id ?? 'N/A'}</strong>
                <p>{alert.triggered_by_rule || 'Risk rule triggered'}</p>
              </div>
              <span className={`badge ${String(alert.severity || 'low').toLowerCase()}`}>
                {alert.severity || 'LOW'}
              </span>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}

export default AlertsPanel;
