// Observabilidade da aplicação (A3): métricas Prometheus + log JSON por requisição.
//
//  - GET /metrics  → métricas no formato Prometheus (latência, tráfego, erros,
//                    CPU/memória do processo e a versão em execução)
//  - stdout        → uma linha JSON por requisição, coletada pelo Promtail → Loki
const client = require("prom-client");

const register = new client.Registry();
client.collectDefaultMetrics({ register }); // CPU, memória, event loop, GC...

const httpDuration = new client.Histogram({
  name: "http_request_duration_seconds",
  help: "Duração das requisições HTTP em segundos",
  labelNames: ["method", "route", "status_code"],
  buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5],
  registers: [register],
});

const httpRequests = new client.Counter({
  name: "http_requests_total",
  help: "Total de requisições HTTP",
  labelNames: ["method", "route", "status_code"],
  registers: [register],
});

// Gauge "informativo": o valor é sempre 1 e a versão vai no rótulo.
// É o que alimenta o painel "Versão no ar" do Grafana.
new client.Gauge({
  name: "app_info",
  help: "Versão da aplicação em execução",
  labelNames: ["version"],
  registers: [register],
}).set({ version: process.env.APP_VERSION || "dev" }, 1);

// Normaliza a rota para não explodir a cardinalidade das métricas:
//  - /api/tasks/42 → /api/tasks/:id
//  - qualquer 404 vira "nao_encontrada" (evita um rótulo novo por URL inventada)
function routeLabel(req, res) {
  if (res.statusCode === 404) return "nao_encontrada";
  return req.originalUrl.split("?")[0].replace(/\/\d+(?=\/|$)/g, "/:id");
}

function metricsMiddleware(req, res, next) {
  if (req.path === "/metrics") return next(); // não mede o próprio scrape

  const inicio = process.hrtime.bigint();

  res.on("finish", () => {
    const segundos = Number(process.hrtime.bigint() - inicio) / 1e9;
    const labels = {
      method: req.method,
      route: routeLabel(req, res),
      status_code: String(res.statusCode),
    };
    httpDuration.observe(labels, segundos);
    httpRequests.inc(labels);

    // Sem log nos testes (o Jest define NODE_ENV=test) para não poluir a saída.
    if (process.env.NODE_ENV !== "test") {
      console.log(
        JSON.stringify({
          ts: new Date().toISOString(),
          level: res.statusCode >= 500 ? "error" : res.statusCode >= 400 ? "warn" : "info",
          msg: "http_request",
          method: req.method,
          path: req.originalUrl,
          status: res.statusCode,
          duration_ms: Math.round(segundos * 1000),
        })
      );
    }
  });

  next();
}

async function metricsHandler(_req, res) {
  res.set("Content-Type", register.contentType);
  res.end(await register.metrics());
}

module.exports = { metricsMiddleware, metricsHandler };
