import {
  ArcElement,
  CategoryScale,
  Chart as ChartJS,
  Filler,
  Legend,
  LineElement,
  LinearScale,
  PointElement,
  Tooltip
} from 'chart.js';
import { Doughnut, Line } from 'react-chartjs-2';

ChartJS.register(
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  ArcElement,
  Tooltip,
  Legend,
  Filler
);

function DashboardCharts({ balancesByType, activityByDay }) {
  const balanceEntries = Object.entries(balancesByType || {});
  const hasBalanceData = balanceEntries.length > 0;

  const balanceChartData = {
    labels: hasBalanceData ? balanceEntries.map(([type]) => type) : ['No Data'],
    datasets: [
      {
        data: hasBalanceData ? balanceEntries.map(([, amount]) => Number(amount)) : [1],
        backgroundColor: hasBalanceData
          ? ['#0e5ba8', '#18a999', '#7aa6d3', '#2c7be5', '#9ad0ec']
          : ['#dfe8f5'],
        borderWidth: 0
      }
    ]
  };

  const activityData = activityByDay || [];
  const hasActivityData = activityData.length > 0;

  const activityChartData = {
    labels: hasActivityData ? activityData.map((item) => item.day) : ['No Data'],
    datasets: [
      {
        label: 'Transactions',
        data: hasActivityData ? activityData.map((item) => item.count) : [0],
        borderColor: '#0e5ba8',
        backgroundColor: 'rgba(14, 91, 168, 0.18)',
        pointRadius: 3,
        pointHoverRadius: 5,
        tension: 0.35,
        fill: true
      }
    ]
  };

  const lineOptions = {
    responsive: true,
    maintainAspectRatio: false,
    plugins: {
      legend: { display: false }
    },
    scales: {
      y: {
        beginAtZero: true,
        ticks: {
          precision: 0
        }
      }
    }
  };

  const doughnutOptions = {
    responsive: true,
    maintainAspectRatio: false,
    plugins: {
      legend: {
        position: 'bottom'
      }
    },
    cutout: '65%'
  };

  return (
    <section className="dashboard-charts">
      <article className="panel chart-panel">
        <h3>Balance by Account Type</h3>
        <div className="chart-wrap">
          <Doughnut data={balanceChartData} options={doughnutOptions} />
        </div>
      </article>

      <article className="panel chart-panel">
        <h3>Transaction Activity (Last 7 Days)</h3>
        <div className="chart-wrap">
          <Line data={activityChartData} options={lineOptions} />
        </div>
      </article>
    </section>
  );
}

export default DashboardCharts;
