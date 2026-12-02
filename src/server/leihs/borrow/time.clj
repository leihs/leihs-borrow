(ns leihs.borrow.time
  (:require [java-time.api :as java-time])
  (:import [java.time.format DateTimeFormatter]))

(defn now []
  (java-time/local-date-time (java-time/instant) "UTC"))

(defn past-date? [date]
  (java-time/after?
   (java-time/local-date)
   (java-time/local-date DateTimeFormatter/ISO_LOCAL_DATE (.toString date))))
