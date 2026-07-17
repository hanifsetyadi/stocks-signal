from datetime import datetime, timedelta
from airflow.decorators import dag, task

default_args = {
    'owner': 'data_engineer',
    'depends_on_past': False,
    'email_on_failure': False,
    'email_on_retry': False,
    'retries': 1,
    'retry_delay': timedelta(minutes=2),
}

@dag(
    dag_id='stock_market_taskflow_pipeline',
    default_args=default_args,
    description='Monthly Workflow to Fetch Monthly Recap of Stock Report',
    schedule_interval='0 1 1 * *',
    start_date=datetime(2020, 1, 1),
    catchup=False,
    tags=['stock', 'kafka', 'spark', 'duckdb', 'taskflow'],
)
def stock_pipeline():
    @task(task_id='run_producer')
    def run_producer_task():
        from src.producer import fetch_and_stream
        fetch_and_stream()

    @task(task_id='run_spark_consumer')
    def run_spark_consumer_task():
        from src.consumer import consumer
        consumer()

    @task(task_id='run_load_to_postgres')
    def run_load_to_postgres_task():
        from src.load_to_postgres import load_to_postgres
        load_to_postgres()

    producer_step = run_producer_task()
    consumer_step = run_spark_consumer_task()
    load_step = run_load_to_postgres_task()

    producer_step >> consumer_step >> load_step
    
stock_pipeline()