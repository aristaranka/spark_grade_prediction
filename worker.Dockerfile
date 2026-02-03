FROM p5-base

# Set Spark environment variables to match actual installation path
ENV SPARK_HOME=/spark-3.5.7-bin-hadoop3
ENV PATH=$PATH:$SPARK_HOME/bin:$SPARK_HOME/sbin

# Expose Spark worker ports
EXPOSE 8081

# Start Spark worker - connect to master at boss:7077
CMD ["/bin/bash", "-c", "$SPARK_HOME/sbin/start-worker.sh spark://boss:7077 && tail -f $SPARK_HOME/logs/*"]
