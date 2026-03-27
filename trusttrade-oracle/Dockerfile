FROM golang:1.22-alpine AS builder
WORKDIR /app
COPY go.mod ./
RUN go mod download
COPY *.go ./
RUN go build -o trusttrade-oracle .

FROM alpine:3.18
WORKDIR /app
COPY --from=builder /app/trusttrade-oracle .
EXPOSE 8080
CMD ["./trusttrade-oracle"]