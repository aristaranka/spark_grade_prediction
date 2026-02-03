FROM p5-base

# Set Spark environment variables to match actual installation path
ENV SPARK_HOME=/spark-3.5.7-bin-hadoop3
ENV PATH=$PATH:$SPARK_HOME/bin:$SPARK_HOME/sbin

# Expose Spark master ports
EXPOSE 7077 8080

# Start Spark master and keep container running
CMD ["/bin/bash", "-c", "$SPARK_HOME/sbin/start-master.sh -h boss && tail -f $SPARK_HOME/logs/*"]
