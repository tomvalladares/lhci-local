FROM patrickhulce/lhci-client:0.14.0

USER root

WORKDIR /app

COPY entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh && chown -R lhci:lhci /app

USER lhci

ENTRYPOINT ["/app/entrypoint.sh"]
