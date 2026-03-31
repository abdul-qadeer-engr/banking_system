function formatCurrency(amount) {
  return Number(amount || 0).toLocaleString(undefined, {
    style: 'currency',
    currency: 'PKR',
    maximumFractionDigits: 2
  });
}

function StatsCards({ totalBalance, totalAccounts, transactionCount, criticalAlerts }) {
  const cards = [
    {
      key: 'balance',
      title: 'Total Balance',
      value: formatCurrency(totalBalance),
      tone: 'primary'
    },
    {
      key: 'accounts',
      title: 'Active Accounts',
      value: Number(totalAccounts || 0).toLocaleString(),
      tone: 'neutral'
    },
    {
      key: 'transactions',
      title: 'Recent Transactions',
      value: Number(transactionCount || 0).toLocaleString(),
      tone: 'info'
    },
    {
      key: 'alerts',
      title: 'Critical Alerts',
      value: Number(criticalAlerts || 0).toLocaleString(),
      tone: criticalAlerts > 0 ? 'danger' : 'success'
    }
  ];

  return (
    <section className="dashboard-stats">
      {cards.map((card) => (
        <article key={card.key} className={`stat-card ${card.tone}`}>
          <p>{card.title}</p>
          <h3>{card.value}</h3>
        </article>
      ))}
    </section>
  );
}

export default StatsCards;
