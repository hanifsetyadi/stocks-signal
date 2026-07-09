from pyspark.sql import SparkSession
from pyspark.sql.functions import from_json, col, to_date, year, month, dayofmonth
from pyspark.sql.types import StructType, StructField, StringType, DoubleType, LongType

def consumer():
    schema = StructType([
        StructField("ticker",       StringType(),  True),
        StructField("date",         StringType(),  True),
        StructField("open",         DoubleType(),  True),
        StructField("high",         DoubleType(),  True),
        StructField("low",          DoubleType(),  True),
        StructField("close",        DoubleType(),  True),
        StructField("volume",       LongType(),    True),
        StructField("ingested_at",  StringType(),  True),
    ])

    spark = SparkSession.builder \
        .appName("StockKafkaConsumer") \
        .config("spark.jars.packages", "org.apache.spark:spark-sql-kafka-0-10_2.13:4.1.1") \
        .getOrCreate()

    spark.sparkContext.setLogLevel("WARN")

    raw_df = spark.readStream \
        .format("kafka") \
        .option("kafka.bootstrap.servers", "localhost:9092") \
        .option("subscribe", "stock_prices") \
        .option("startingOffsets", "earliest") \
        .load()

    parsed_df = raw_df.select(
        from_json(col("value").cast("string"), schema).alias("data")
    ).select("data.*")

    final_df = parsed_df \
        .withColumn("date",  to_date(col("date"), "yyyy-MM-dd")) \
        .withColumn("year",  year(col("date"))) \
        .withColumn("month", month(col("date"))) \
        .withColumn("day",   dayofmonth(col("date"))) \
        .withColumn("ingested_at", col("ingested_at").cast("timestamp")) \
        .filter(col("ticker").isNotNull()) \
        .filter(col("close") > 0)

    query = final_df.writeStream \
        .format("parquet") \
        .outputMode("append") \
        .option("path", "../data/bronze/stock_prices/") \
        .option("checkpointLocation", "../data/checkpoints/stock_prices/") \
        .partitionBy("year", "month", "day") \
        .trigger(processingTime="30 seconds") \
        .start()

    query.awaitTermination()

if __name__ == "__main__":
    consumer()