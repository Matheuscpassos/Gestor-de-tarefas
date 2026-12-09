const request = require("supertest");
const { buildTestApp } = require("./testUtils");

describe("GET /metrics", () => {
  let app, db;

  beforeEach(() => {
    ({ app, db } = buildTestApp());
  });

  afterEach(() => db.close());

  test("expõe métricas no formato Prometheus, incluindo as das requisições feitas", async () => {
    await request(app).get("/api/tasks");
    await request(app).get("/rota-que-nao-existe");

    const res = await request(app).get("/metrics");

    expect(res.status).toBe(200);
    expect(res.headers["content-type"]).toMatch(/text\/plain/);
    expect(res.text).toMatch(/http_requests_total\{[^}]*route="\/api\/tasks"[^}]*status_code="200"[^}]*\} 1/);
    expect(res.text).toMatch(/route="nao_encontrada"/);
    expect(res.text).toMatch(/http_request_duration_seconds_bucket/);
    expect(res.text).toMatch(/app_info\{version="[^"]+"\} 1/);
    expect(res.text).toMatch(/process_cpu_seconds_total/);
  });
});
