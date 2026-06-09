'use strict';

// Hardcoded platform data — in a real system this would come from a database.
// The backend exposes this via REST API; the frontend fetches and renders it.
const platformData = {
  info: {
    name: 'Xoriant Self-Service Deployment Platform',
    version: '1.0.0',
    powered_by: 'Azure Container Apps',
    company: 'Xoriant Solutions',
  },

  // Platform statistics shown in the UI stats bar
  stats: {
    deployments_total: 142,
    active_deployments: 7,
    uptime_percent: 99.95,
    avg_deploy_time_seconds: 45,
  },

  // Feature cards rendered on the homepage — fetched from backend, not hardcoded in HTML
  features: [
    {
      id: 1,
      icon: '🚀',
      title: 'Auto Deployment',
      description:
        'Seamless CI/CD pipeline integrated directly with GitHub Actions. Just git push to deploy your code automatically to Azure.',
    },
    {
      id: 2,
      icon: '🐳',
      title: 'Docker Containerization',
      description:
        'Applications are automatically packaged into lightweight, portable Docker containers ensuring consistency across environments.',
    },
    {
      id: 3,
      icon: '🛡️',
      title: 'ModSecurity WAF Protection',
      description:
        'Enterprise-grade Web Application Firewall using Nginx and the OWASP Core Rule Set to block malicious traffic instantly.',
    },
    {
      id: 4,
      icon: '☁️',
      title: 'Azure Cloud Infrastructure',
      description:
        'Highly available, scalable, and secure infrastructure provisioned automatically via Terraform on Microsoft Azure.',
    },
    {
      id: 5,
      icon: '⚙️',
      title: 'Terraform Infrastructure as Code',
      description:
        'Infrastructure is fully automated using Terraform. Every resource on Azure is provisioned, managed and destroyed through code — no manual setup required.',
    },
  ],
};

module.exports = platformData;
