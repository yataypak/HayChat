FROM golang:1.23-alpine AS build
WORKDIR /src
COPY go.mod ./
COPY . .
RUN go mod download
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/haychat-api .
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/haychat-migrate ./cmd/migrate

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /out/haychat-api /haychat-api
COPY --from=build /out/haychat-migrate /haychat-migrate
EXPOSE 8080
USER nonroot:nonroot
ENTRYPOINT ["/haychat-api"]
