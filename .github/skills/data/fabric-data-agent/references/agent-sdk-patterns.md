# Data Agent SDK Patterns

Reference for the `fabric-data-agent` skill (`fabric_data_agent_sdk`, pre-installed in Fabric).

## Create, configure, publish

```python
from fabric_data_agent_sdk import DataAgentManagementClient

client = DataAgentManagementClient(workspace_name="Analytics",
                                   workspace_id="<workspace-guid>")  # id optional if name is unique
name = "Sales Analytics Agent"
agent = client.create_agent(name=name, description="Answers sales questions from the Gold Lakehouse")
client.set_instructions(agent_name=name, instructions=INSTRUCTIONS)  # see instruction-templates.md
client.add_datasource(agent_name=name, lakehouse_name="Gold_LH",
                      tables=["fact_sales", "dim_product", "dim_customer", "dim_date", "dim_store"])
client.add_example(agent_name=name,
                   question="Top 10 products by revenue",
                   sql="""SELECT TOP 10 p.product_name, SUM(f.amount) AS total_sales
FROM fact_sales f JOIN dim_product p ON f.product_key = p.product_key
GROUP BY p.product_name ORDER BY total_sales DESC""")
client.publish(agent_name=name)
```

Few-shot SQL is T-SQL (`TOP`, `DATEPART`, `DATEADD(DAY, -90, GETDATE())`); run each on the SQL
endpoint before `add_example`.

## Query and validate

`DataAgentQueryClient(workspace_name=..., agent_name=...).query(question)` returns a response with
`answer`, `generated_sql` and `result_data`.

```python
from fabric_data_agent_sdk import DataAgentQueryClient

def validate_agent(qc, cases):
    """cases: [{"question": str, "expected_value": any, "tolerance": float (default 0.01)}]"""
    details = []
    for c in cases:
        try:
            r = qc.query(c["question"])
            exp, act = c["expected_value"], r.result_data
            if isinstance(exp, (int, float)):
                ok = abs(act - exp) / max(abs(exp), 1) <= c.get("tolerance", 0.01)
            else:
                ok = str(act).strip() == str(exp).strip()
            details.append({"question": c["question"], "expected": exp, "actual": act,
                            "passed": ok, "sql": r.generated_sql})
        except Exception as e:
            details.append({"question": c["question"], "passed": False, "error": str(e)})
    accuracy = round(100 * sum(d["passed"] for d in details) / len(details), 1) if details else 0
    return {"accuracy": accuracy, "pass": accuracy >= 80, "details": details}

qc = DataAgentQueryClient(workspace_name="Analytics", agent_name="Sales Analytics Agent")
```

## Reproducible notebooks

Save the create and validate steps as `agent_creation.ipynb` and `agent_validation.ipynb`
(nbformat 4, kernelspec `python3`): a markdown cell with agent name, timestamp and Lakehouse, then
one code cell per SDK call above.
