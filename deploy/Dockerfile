FROM debian:bookworm-slim
WORKDIR /app
ENV HOME=/tmp HOST=0.0.0.0 PORT=9101 MAX_ROOMS=4
COPY godot /app/godot
COPY godot.pck /app/godot.pck
USER 65534:65534
EXPOSE 9101
ENTRYPOINT ["/app/godot", "--headless", "--audio-driver", "Dummy", "--", "--server"]
