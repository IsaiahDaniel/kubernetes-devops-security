# kubernetes-devops-security

## Java Requirement

The Java application and container runtime require Java 25. Build it with JDK 25:

`mvn clean test`

## Fork and Clone this Repo

## Clone to Desktop and VM

## NodeJS Microservice - Docker Image -
`docker run -p 8787:5000 siddharth67/node-service:v1`

`curl localhost:8787/plusone/99`
 
## NodeJS Microservice - Kubernetes Deployment -
`kubectl create deploy node-app --image siddharth67/node-service:v1`

`kubectl expose deploy node-app --name node-service --port 5000 --type ClusterIP`

`curl node-service-ip:5000/plusone/99`


## Jenkins Login

`server jenkins:
username: easy_daniels
password: 12345678!!`

curl -sS --cookie-jar /tmp/cookies \
-u 'easy_daniels:12345678!!' \
http://localhost:8080/crumbIssuer/api/json | jq -r '.crumb'