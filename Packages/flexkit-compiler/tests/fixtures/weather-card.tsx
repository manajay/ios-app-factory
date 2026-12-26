function WeatherCard(props) {
  const [temp, setTemp] = FlexKit.useState(0);

  FlexKit.useEffect(() => {
    FlexKit.Network.httpGet(`/weather/${props.city}`)
      .then(data => setTemp(data.temperature));
  }, [props.city]);

  return (
    <View style={styles.card}>
      <Text style={styles.temp}>{temp}°C</Text>
      {props.showIcon && <Image src={props.iconUrl} style={styles.icon} />}
    </View>
  );
}

const styles = FlexKit.StyleSheet.create({
  card: { padding: 16, backgroundColor: '#fff', borderRadius: 12 },
  temp: { fontSize: 32, fontWeight: 'bold' },
  icon: { width: 48, height: 48 },
});
