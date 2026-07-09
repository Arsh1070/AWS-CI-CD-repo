#!/bin/bash
sleep 5
curl -f http://localhost:3000/health || curl -f http://localhost:8080/health
