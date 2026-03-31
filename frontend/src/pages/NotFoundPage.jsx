import { Link } from 'react-router-dom';

function NotFoundPage() {
  return (
    <div className="empty-state">
      <h2>Page not found</h2>
      <p>The page you are looking for does not exist in this banking portal.</p>
      <Link to="/dashboard">Return to dashboard</Link>
    </div>
  );
}

export default NotFoundPage;
