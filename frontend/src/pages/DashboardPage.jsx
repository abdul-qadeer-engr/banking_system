import { useEffect, useMemo, useState } from 'react';
import apiClient from '../api/client';
import { useAuth } from '../context/AuthContext';
import AlertsPanel from '../components/dashboard/AlertsPanel';
import DashboardCharts from '../components/dashboard/DashboardCharts';
import RecentTransactions from '../components/dashboard/RecentTransactions';
import StatsCards from '../components/dashboard/StatsCards';

function DashboardPage() {
  const { user } = useAuth();
  const [accounts, setAccounts] = useState([]);
  const [auditLogs, setAuditLogs] = useState([]);
  const [alerts, setAlerts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const canViewRiskData = ['Owner', 'Manager', 'Finance Director'].includes(user.role);

  useEffect(() => {
    const loadDashboardData = async () => {
      setLoading(true);
      setError('');

      try {
        const accountRequest = apiClient.get('/accounts?limit=100');

        const privilegedRequests = canViewRiskData
          ? [
              apiClient.get('/audit-logs?limit=40').catch(() => ({ data: { data: [] } })),
              apiClient.get('/fraud-alerts?limit=6').catch(() => ({ data: { data: [] } }))
            ]
          : [Promise.resolve({ data: { data: [] } }), Promise.resolve({ data: { data: [] } })];

        const [accountsResponse, auditResponse, alertsResponse] = await Promise.all([
          accountRequest,
          ...privilegedRequests
        ]);

        setAccounts(accountsResponse.data.data || []);
        setAuditLogs(auditResponse.data.data || []);
        setAlerts(alertsResponse.data.data || []);
      } catch (err) {
        setError(err.response?.data?.message || 'Failed to load dashboard data');
      } finally {
        setLoading(false);
      }
    };

    loadDashboardData();
  }, [canViewRiskData]);

  const totalBalance = useMemo(
    () => accounts.reduce((sum, account) => sum + Number(account.balance || 0), 0),
    [accounts]
  );

  const balancesByType = useMemo(
    () =>
      accounts.reduce((acc, account) => {
        const key = String(account.account_type || 'other').toUpperCase();
        acc[key] = (acc[key] || 0) + Number(account.balance || 0);
        return acc;
      }, {}),
    [accounts]
  );

  const recentTransactions = useMemo(
    () =>
      (auditLogs || [])
        .filter((entry) => {
          const action = String(entry.action || '').toLowerCase();
          const entity = String(entry.entity_name || '').toLowerCase();
          return (
            action.includes('deposit') ||
            action.includes('withdraw') ||
            action.includes('transfer') ||
            entity.includes('transaction')
          );
        })
        .slice(0, 8),
    [auditLogs]
  );

  const activityByDay = useMemo(() => {
    const bucket = new Map();

    recentTransactions.forEach((entry) => {
      const day = new Date(entry.created_at).toLocaleDateString(undefined, {
        month: 'short',
        day: 'numeric'
      });

      bucket.set(day, (bucket.get(day) || 0) + 1);
    });

    return Array.from(bucket.entries()).map(([day, count]) => ({ day, count }));
  }, [recentTransactions]);

  const criticalAlerts = useMemo(
    () =>
      alerts.filter((alert) => ['high', 'critical'].includes(String(alert.severity || '').toLowerCase())).length,
    [alerts]
  );

  return (
    <section className="page-stack">
      {error ? <div className="error-box">{error}</div> : null}
      {loading ? <div className="panel">Loading dashboard...</div> : null}

      <StatsCards
        totalBalance={totalBalance}
        totalAccounts={accounts.length}
        transactionCount={recentTransactions.length}
        criticalAlerts={criticalAlerts}
      />

      <DashboardCharts balancesByType={balancesByType} activityByDay={activityByDay} />

      <section className="dashboard-secondary-grid">
        <RecentTransactions items={recentTransactions} />
        <AlertsPanel alerts={alerts.slice(0, 6)} />
      </section>
    </section>
  );
}

export default DashboardPage;
